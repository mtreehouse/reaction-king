import 'dart:math';

import 'package:flutter/material.dart';

/// 모든 미니게임의 공통 규칙.
///
/// 게임은 일정 간격으로 [nextFrame]을 호출해 문제(프레임)를 바꾼다.
/// [isTarget]이 true인 순간에 누르면 득점, false일 때 누르면 감점.
///
/// 움직이는 모드는 [frameSeconds]로 프레임 길이를 직접 정하고,
/// [update]에서 시간에 따라 [isTarget]을 바꾼다.
abstract class MiniGame {
  /// 모드 이름 (인트로에 크게 표시)
  String get title;

  /// 언제 눌러야 하는지 (인트로·플레이 중 상단에 표시)
  String get hint;

  /// 지금 누르면 득점인지
  bool get isTarget;

  /// 다음 프레임 생성. [wantTarget]이면 정답(이 나오는) 프레임을 만든다.
  void nextFrame(Random rnd, bool wantTarget);

  /// 현재 프레임을 [size] 영역 안에 그린다.
  /// 같은 내용이 위(180° 회전)·아래에 두 번 그려진다.
  void render(Canvas canvas, Size size);

  /// 움직이는 모드의 프레임 길이(초). null이면 난이도 설정을 따른다.
  double? get frameSeconds => null;

  /// 움직이는 모드용. 플레이 중에만 호출된다.
  void update(double dt) {}

  /// 난이도 0(쉬움)~3(미친). 만든 직후 게임이 넣어 준다.
  int difficulty = 1;

  /// 단순 반응 모드(흰색, 원 찾기 등). '짧은 모드 늘리기' 설정에 쓰인다.
  bool get isShort => false;
}

/// 판 위의 기본 글자색 (밝은 판 위의 검정)
const ink = Color(0xFF151515);

/// 게임판 바탕색 (밝은 회색)
const boardColor = Color(0xFFE6E6E6);
const inkMuted = Color(0xFF707070);

/// 같으면 1, 다르면 난이도에 따라 차이가 줄어드는 배율.
/// 쉬움 18~25%, 보통 12~18%, 어려움 8~12%, 미친 5~8%
double diffRatio(Random rnd, bool same, int difficulty) {
  if (same) return 1;
  const ranges = [(0.18, 0.25), (0.12, 0.18), (0.08, 0.12), (0.05, 0.08)];
  final (lo, hi) = ranges[difficulty.clamp(0, 3)];
  final d = lo + rnd.nextDouble() * (hi - lo);
  return rnd.nextBool() ? 1 + d : 1 - d;
}

T pick<T>(Random rnd, List<T> list) => list[rnd.nextInt(list.length)];

double randRange(Random rnd, double a, double b) =>
    a + rnd.nextDouble() * (b - a);

// ───────────────────────── 그리기 도우미 ─────────────────────────

void drawText(
  Canvas canvas,
  String text,
  Offset center, {
  double size = 32,
  Color color = ink,
  FontWeight weight = FontWeight.w800,
  double maxWidth = 2000,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: size,
        color: color,
        fontWeight: weight,
        height: 1.1,
        fontFamily: 'Roboto', // 기기 기본 글꼴 (한글은 시스템 글꼴로 대체됨)
        fontFamilyFallback: const ['NotoColorEmoji'],
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);
  tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
}

/// 이모지를 그린다. [silhouette]이면 검은 실루엣으로 (원본 게임처럼).
void drawEmoji(Canvas canvas, String emoji, Offset center, double size,
    {bool silhouette = true}) {
  if (!silhouette) {
    drawText(canvas, emoji, center, size: size);
    return;
  }
  final bounds = Rect.fromCenter(center: center, width: size * 2, height: size * 2);
  canvas.saveLayer(
      bounds, Paint()..colorFilter = const ColorFilter.mode(ink, BlendMode.srcIn));
  drawText(canvas, emoji, center, size: size);
  canvas.restore();
}

/// 정사각형 작업 영역: 반쪽 화면 가운데의 min(w,h) 정사각형.
/// 0~1 좌표를 화면 좌표로 바꿀 때 쓴다.
class SquareMap {
  SquareMap(Size size)
      : side = min(size.width, size.height),
        origin = Offset(
          (size.width - min(size.width, size.height)) / 2,
          (size.height - min(size.width, size.height)) / 2,
        );

  final double side;
  final Offset origin;

  Offset p(double x, double y) => origin + Offset(x * side, y * side);
  double l(double v) => v * side;
}

enum ShapeType { circle, square, triangle, diamond, hexagon, star }

const shapeColors = [
  Color(0xFFE53950),
  Color(0xFF1E7FE0),
  Color(0xFFF2B705),
  Color(0xFF2EAD4B),
];

void drawShape(Canvas canvas, ShapeType type, Offset c, double r, Color color) {
  final paint = Paint()..color = color;
  switch (type) {
    case ShapeType.circle:
      canvas.drawCircle(c, r, paint);
    case ShapeType.square:
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: r * 1.7, height: r * 1.7),
            Radius.circular(r * 0.18)),
        paint,
      );
    case ShapeType.triangle:
      canvas.drawPath(_poly(c, r, 3, -pi / 2), paint);
    case ShapeType.diamond:
      final p = Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + r * 0.75, c.dy)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - r * 0.75, c.dy)
        ..close();
      canvas.drawPath(p, paint);
    case ShapeType.hexagon:
      canvas.drawPath(_poly(c, r, 6, 0), paint);
    case ShapeType.star:
      final p = Path();
      for (var i = 0; i < 10; i++) {
        final rr = i.isEven ? r : r * 0.45;
        final a = -pi / 2 + i * pi / 5;
        final pt = c + Offset(cos(a) * rr, sin(a) * rr);
        if (i == 0) {
          p.moveTo(pt.dx, pt.dy);
        } else {
          p.lineTo(pt.dx, pt.dy);
        }
      }
      p.close();
      canvas.drawPath(p, paint);
  }
}

Path _poly(Offset c, double r, int n, double start) {
  final p = Path();
  for (var i = 0; i < n; i++) {
    final a = start + i * 2 * pi / n;
    final pt = c + Offset(cos(a) * r, sin(a) * r);
    if (i == 0) {
      p.moveTo(pt.dx, pt.dy);
    } else {
      p.lineTo(pt.dx, pt.dy);
    }
  }
  return p..close();
}

/// 겹치지 않게 놓을 칸 좌표(0~1 비율)를 [count]개 고른다.
List<Offset> randomCells(Random rnd, int cols, int rows, int count) {
  final cells = <Offset>[];
  for (var y = 0; y < rows; y++) {
    for (var x = 0; x < cols; x++) {
      cells.add(Offset((x + 0.5) / cols, (y + 0.5) / rows));
    }
  }
  cells.shuffle(rnd);
  return cells.take(count).map((o) {
    final jx = (rnd.nextDouble() - 0.5) * 0.3 / cols;
    final jy = (rnd.nextDouble() - 0.5) * 0.3 / rows;
    // 가장자리에서 잘리지 않도록 안쪽 86% 영역에만 놓는다
    return Offset(0.07 + (o.dx + jx) * 0.86, 0.07 + (o.dy + jy) * 0.86);
  }).toList();
}

/// 격자 [open] 위에서 a에서 b로 상하좌우로 갈 수 있는지 (BFS).
bool gridConnected(List<List<bool>> open, Point<int> a, Point<int> b) {
  final rows = open.length, cols = open[0].length;
  if (!open[a.y][a.x] || !open[b.y][b.x]) return false;
  final seen = List.generate(rows, (_) => List.filled(cols, false));
  final queue = <Point<int>>[a];
  seen[a.y][a.x] = true;
  while (queue.isNotEmpty) {
    final p = queue.removeLast();
    if (p == b) return true;
    for (final d in const [Point(1, 0), Point(-1, 0), Point(0, 1), Point(0, -1)]) {
      final n = Point(p.x + d.x, p.y + d.y);
      if (n.x < 0 || n.y < 0 || n.x >= cols || n.y >= rows) continue;
      if (seen[n.y][n.x] || !open[n.y][n.x]) continue;
      seen[n.y][n.x] = true;
      queue.add(n);
    }
  }
  return false;
}
