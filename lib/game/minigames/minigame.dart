import 'dart:math';

import 'package:flutter/material.dart';

/// 모든 미니게임의 공통 규칙.
///
/// 게임은 일정 간격으로 [nextFrame]을 호출해 문제(프레임)를 바꾼다.
/// [isTarget]이 true인 순간에 누르면 득점, false일 때 누르면 감점.
abstract class MiniGame {
  /// 모드 이름 (인트로에 크게 표시)
  String get title;

  /// 언제 눌러야 하는지 (인트로·플레이 중 상단에 표시)
  String get hint;

  /// 현재 프레임이 "눌러야 하는" 상태인지
  bool get isTarget;

  /// 다음 프레임 생성. [wantTarget]이면 정답 프레임을 만든다.
  void nextFrame(Random rnd, bool wantTarget);

  /// 화면 반쪽 크기 [size] 안에 현재 프레임을 그린다.
  /// 같은 내용이 위(180° 회전)·아래에 두 번 그려진다.
  void render(Canvas canvas, Size size);
}

// ───────────────────────── 그리기 도우미 ─────────────────────────

void drawText(
  Canvas canvas,
  String text,
  Offset center, {
  double size = 32,
  Color color = Colors.white,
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
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);
  tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
}

enum ShapeType { circle, square, triangle, diamond }

void drawShape(
    Canvas canvas, ShapeType type, Offset c, double r, Color color) {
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
      final p = Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + r * 0.95, c.dy + r * 0.75)
        ..lineTo(c.dx - r * 0.95, c.dy + r * 0.75)
        ..close();
      canvas.drawPath(p, paint);
    case ShapeType.diamond:
      final p = Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + r * 0.8, c.dy)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - r * 0.8, c.dy)
        ..close();
      canvas.drawPath(p, paint);
  }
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
    // 칸 안에서 살짝 흔들어 자연스럽게
    final jx = (rnd.nextDouble() - 0.5) * 0.3 / cols;
    final jy = (rnd.nextDouble() - 0.5) * 0.3 / rows;
    return Offset(o.dx + jx, o.dy + jy);
  }).toList();
}

const shapeColors = [
  Color(0xFFFF5C8A),
  Color(0xFF5CC8FF),
  Color(0xFFFFD25C),
  Color(0xFF8CFF7A),
];
