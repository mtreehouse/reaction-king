import 'dart:math';

import 'package:flutter/material.dart';

/// 모든 미니게임의 공통 규칙. 원본 4 Player Reactor의 GameMode 구조를 따른다.
///
/// 한 판(라운드)의 흐름:
/// 1. 모드를 만들 때 [init]을 한 번 부른다. (원본 init)
/// 2. 판이 시작될 때마다 [startRound]를 부른다. (원본 STATE_START가 끝나는 순간)
/// 3. 그 뒤 매 프레임 [update]를 부른다. 문제를 바꾸는 시점, 움직임, 정답이 나오는 시점은
///    모드가 스스로 정한다. (원본 timerFinished + draw 안의 움직임)
/// 4. [accepting]이 true일 때 누가 누르면 판이 끝난다.
///    [isTarget]이면 +1(원본 STATE_SHARP), 아니면 −1(원본 STATE_TIMING).
///
/// 화면 구성 (원본과 같음):
/// - [render]: 가운데 공용 판에 한 번만 그린다. 판은 원본처럼 옆으로 눕혀서 그려지므로
///   위·아래 플레이어 모두 옆에서 보게 된다. size는 눕힌 판의 논리 크기이고,
///   원본 좌표와 맞추려면 `scale = size.height / 320`(원본 pixelScale)을 쓴다.
///   원본의 화면 중심 (p17/2, p18/2)이 size의 중심이다.
/// - [renderFacing]: 판의 위쪽 절반(180° 회전)과 아래쪽 절반에 각각 그린다.
///   글자처럼 각 플레이어가 바로 읽어야 하는 것(원본 middleText)은 여기에 그린다.
///   size는 판의 절반이고, 아래쪽 가장자리가 그 플레이어 쪽이다.
/// - [hint]는 플레이어 버튼 안쪽 가장자리에 그려진다. (원본 currentTaskUpper/Lower)
abstract class MiniGame {
  /// 모드 이름 (인트로에 크게 표시)
  String get title;

  /// 언제 눌러야 하는지 (인트로와 플레이어 버튼에 표시)
  String get hint;

  /// 0 쉬움, 1 보통, 2 어려움, 3 매우 어려움. [init] 전에 엔진이 넣는다.
  int difficulty = 1;

  /// 지금 누르면 득점인지 (원본 STATE_SHARP)
  bool get isTarget;

  /// 지금 누르는 것을 판정하는지. false면 터치를 무시한다.
  bool get accepting => true;

  /// 모드를 만들 때 한 번. (원본 init)
  void init(Random rnd) {}

  /// 판이 새로 시작될 때. 정답 상태가 아닌 첫 문제를 만든다.
  void startRound(Random rnd);

  /// 매 프레임. [dt]는 초. 원본은 30fps로 draw를 불렀으므로
  /// 원본의 "프레임마다 +v" 움직임은 `v * dt * 30`으로 옮긴다.
  void update(double dt, Random rnd);

  /// 가운데 공용 판 (눕혀서 한 번 그림)
  void render(Canvas canvas, Size size);

  /// 플레이어 쪽을 향해 한 번씩 그리는 글자 등
  void renderFacing(Canvas canvas, Size size) {}

  /// 다음 문제까지 남은 시간 비율(1→0). null이면 막대를 그리지 않는다.
  /// (원본 timer(ms, true)의 진행 막대)
  double? get progress => null;

  // ───────── 판정 뒤 정답 보여 주기 ─────────
  // 누군가 누르면 엔진은 판 전체를 파랑/빨강으로 잠깐 번쩍인 뒤,
  // [hasReveal]인 모드는 색을 걷어 판을 다시 보여 주고 [reveal]로 정답 연출을 돌린다.
  // 연출이 끝난 뒤에도 잠시 그대로 두었다가 다음 판으로 넘어간다.

  /// 판정 뒤 정답을 맞대어 보여 주는 움직임에 걸리는 시간(초). 0이면 멈춘 화면 그대로.
  double get revealSeconds => 0;

  /// 판정 뒤 각 플레이어 쪽에 글자로 보여 줄 정답 (예: '가로 120 · 세로 100').
  /// 판정 순간의 상태로 만든다. null이면 글자 없음.
  String? get answerText => null;

  /// 판정 화면에서 매 프레임 부른다. [t]는 정답 연출이 시작된 뒤 흐른 초(0부터).
  /// 누른 순간에도 t = 0으로 한 번 부른다. 이때부터는 [update]가 불리지 않는다.
  void reveal(double t) {}

  /// 판정 뒤 판을 다시 보여 줄지. 연출이나 정답 글자가 있으면 true.
  bool get hasReveal => revealSeconds > 0 || answerText != null;
}

/// 원본의 timer(ms) / timerFinished() 구조를 그대로 옮기기 쉽게 만든 바탕 클래스.
///
/// [startRound]에서 첫 문제를 만들고 [timer]를 건다. 시간이 다 되면 [onTimer]가 불린다.
/// 원본 timerFinished의 STATE_TIMING / STATE_SHARP 분기를 [onTimer]에 옮기고,
/// draw 안에서 프레임마다 움직이던 코드는 [tick]에 옮긴다.
abstract class TimedMiniGame extends MiniGame {
  bool target = false;
  double _left = 0;
  double _total = 0;
  bool _showProgress = false;

  @override
  bool get isTarget => target;

  /// [ms] 밀리초 뒤에 [onTimer]를 부른다. [progress]면 진행 막대를 보여 준다.
  void timer(num ms, {bool progress = false}) {
    _total = ms / 1000;
    _left = _total;
    _showProgress = progress;
  }

  /// 원본 timerFinished
  void onTimer(Random rnd);

  /// 프레임마다 움직이는 것 (원본 draw 안의 움직임)
  void tick(double dt, Random rnd) {}

  @override
  void update(double dt, Random rnd) {
    tick(dt, rnd);
    if (_total <= 0) return;
    _left -= dt;
    if (_left <= 0) {
      _total = 0;
      onTimer(rnd);
    }
  }

  @override
  double? get progress =>
      _showProgress && _total > 0 ? (_left / _total).clamp(0.0, 1.0) : null;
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

/// [box] 안에 다 들어가도록 글자 크기를 [maxSize]에서 [minSize]까지 줄여 가며
/// 여러 줄로 가운데 정렬해 그린다. 설명 문구가 잘리지 않게 할 때 쓴다.
void drawTextFit(
  Canvas canvas,
  String text,
  Rect box, {
  double maxSize = 20,
  double minSize = 9,
  Color color = Colors.white,
  FontWeight weight = FontWeight.w800,
}) {
  if (box.width <= 0 || box.height <= 0) return;
  var size = maxSize;
  late TextPainter tp;
  while (true) {
    tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: weight,
          height: 1.15,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: box.width);
    final fits = tp.height <= box.height &&
        tp.computeLineMetrics().every((l) => l.width <= box.width + 0.5);
    if (fits || size <= minSize) break;
    size -= 1;
  }
  tp.paint(canvas,
      Offset(box.center.dx - tp.width / 2, box.center.dy - tp.height / 2));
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
  Color(0xFFFF5C8A),
  Color(0xFF5CC8FF),
  Color(0xFFFFD25C),
  Color(0xFF8CFF7A),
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
    return Offset(o.dx + jx, o.dy + jy);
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
