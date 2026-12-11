import 'dart:math';

import 'package:flutter/material.dart';

import 'minigame.dart';

// 착시·눈대중 계열 미니게임

const _line = Color(0xFFF4F1FF);
const _accent = Color(0xFF5CC8FF);

/// 같으면 1, 다르면 0.82~0.88 또는 1.12~1.18 배
double _ratio(Random rnd, bool same) {
  if (same) return 1;
  final d = randRange(rnd, 0.12, 0.18);
  return rnd.nextBool() ? 1 + d : 1 - d;
}

// ───────────────────────── 물 높이 ─────────────────────────

class WaterLevelGame extends MiniGame {
  bool _target = false;
  bool _narrowLeft = true;
  double _wNarrow = 0.16, _wWide = 0.34, _hNarrow = 0.5, _hWide = 0.25;

  @override
  String get title => '물의 양';
  @override
  String get hint => '양쪽 물의 양이 같을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _wNarrow = randRange(rnd, 0.13, 0.18);
    _wWide = randRange(rnd, 0.3, 0.4);
    _hNarrow = randRange(rnd, 0.45, 0.62);
    final volume = _wNarrow * _hNarrow;
    _hWide = volume / _wWide * _ratio(rnd, wantTarget);
    _narrowLeft = rnd.nextBool();
    _target = wantTarget;
  }

  void _glass(Canvas canvas, SquareMap m, double cx, double w, double h) {
    const bottom = 0.85, height = 0.72;
    final glass = Rect.fromLTRB(
        m.p(cx - w / 2, 0).dx, m.p(0, bottom - height).dy,
        m.p(cx + w / 2, 0).dx, m.p(0, bottom).dy);
    final water = Rect.fromLTRB(glass.left, m.p(0, bottom - h).dy,
        glass.right, glass.bottom);
    canvas.drawRect(water, Paint()..color = _accent.withValues(alpha: 0.85));
    canvas.drawRect(
        glass,
        Paint()
          ..color = _line
          ..style = PaintingStyle.stroke
          ..strokeWidth = m.l(0.012));
  }

  @override
  void render(Canvas canvas, Size size) {
    final m = SquareMap(size);
    final leftX = 0.28, rightX = 0.72;
    _glass(canvas, m, _narrowLeft ? leftX : rightX, _wNarrow, _hNarrow);
    _glass(canvas, m, _narrowLeft ? rightX : leftX, _wWide, _hWide);
  }
}

// ───────────────────────── 막대 길이 (T 착시) ─────────────────────────

class TIllusionGame extends MiniGame {
  bool _target = false;
  double _h = 0.6, _v = 0.6;

  @override
  String get title => '막대 길이';
  @override
  String get hint => '가로·세로 막대 길이가 같을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _h = randRange(rnd, 0.5, 0.65);
    _v = _h * _ratio(rnd, wantTarget);
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final m = SquareMap(size);
    final paint = Paint()
      ..color = _line
      ..strokeWidth = m.l(0.03)
      ..strokeCap = StrokeCap.butt;
    final baseY = 0.5 + _v / 2;
    canvas.drawLine(m.p(0.5 - _h / 2, baseY), m.p(0.5 + _h / 2, baseY), paint);
    canvas.drawLine(m.p(0.5, baseY), m.p(0.5, baseY - _v), paint);
  }
}

// ───────────────────────── 화살표 길이 (뮐러-라이어) ─────────────────────────

class ArrowIllusionGame extends MiniGame {
  bool _target = false;
  double _a = 0.5, _b = 0.5;

  @override
  String get title => '화살표 길이';
  @override
  String get hint => '두 선 길이가 같을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _a = randRange(rnd, 0.42, 0.55);
    _b = _a * _ratio(rnd, wantTarget);
    _target = wantTarget;
  }

  void _arrow(Canvas canvas, SquareMap m, double y, double len, bool outward,
      Paint paint) {
    final l = 0.5 - len / 2, r = 0.5 + len / 2;
    canvas.drawLine(m.p(l, y), m.p(r, y), paint);
    const f = 0.07;
    final dir = outward ? -1.0 : 1.0; // 바깥(<—>) / 안쪽(>—<)
    for (final (x, side) in [(l, 1.0), (r, -1.0)]) {
      canvas.drawLine(m.p(x, y), m.p(x + dir * side * f, y - f), paint);
      canvas.drawLine(m.p(x, y), m.p(x + dir * side * f, y + f), paint);
    }
  }

  @override
  void render(Canvas canvas, Size size) {
    final m = SquareMap(size);
    final paint = Paint()
      ..color = _line
      ..strokeWidth = m.l(0.018)
      ..strokeCap = StrokeCap.round;
    _arrow(canvas, m, 0.32, _a, false, paint);
    _arrow(canvas, m, 0.7, _b, true, paint);
  }
}

// ───────────────────────── 트랙 크기 (재스트로 착시) ─────────────────────────

class TracksIllusionGame extends MiniGame {
  bool _target = false;
  double _scale = 1;

  @override
  String get title => '트랙 크기';
  @override
  String get hint => '두 트랙 크기가 같을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _scale = _ratio(rnd, wantTarget);
    _target = wantTarget;
  }

  void _track(Canvas canvas, Offset center, double rOut, double rIn,
      Color color) {
    const sweep = pi * 0.42;
    const start = -pi / 2 - sweep / 2;
    final p = Path()
      ..arcTo(Rect.fromCircle(center: center, radius: rOut), start, sweep, true)
      ..arcTo(Rect.fromCircle(center: center, radius: rIn), start + sweep,
          -sweep, false)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  void render(Canvas canvas, Size size) {
    final m = SquareMap(size);
    final rOut = m.l(0.62), rIn = m.l(0.4);
    // 위 트랙의 안쪽(짧은) 가장자리 아래에 아래 트랙의 바깥(긴) 가장자리가 오도록
    final c1 = m.p(0.5, 0.78);
    _track(canvas, c1, rOut, rIn, const Color(0xFFFF5C8A));
    final c2 = c1 + Offset(0, rOut - rIn + m.l(0.05));
    _track(canvas, c2, rOut * _scale, rIn * _scale, _accent);
  }
}

// ───────────────────────── 공이 들어갈까 ─────────────────────────

class BallFitsGame extends MiniGame {
  bool _target = false;
  double _gap = 0.2, _ball = 0.18;

  @override
  String get title => '공이 들어갈까';
  @override
  String get hint => '공이 틈에 들어갈 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _gap = randRange(rnd, 0.16, 0.24);
    final d = randRange(rnd, 0.07, 0.14);
    _ball = wantTarget ? _gap * (1 - d) : _gap * (1 + d);
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final m = SquareMap(size);
    const floorY = 0.85, blockH = 0.3;
    final block = Paint()..color = const Color(0xFF8C7CF0);
    final gapX = 0.66;
    canvas.drawRect(
        Rect.fromPoints(m.p(0.35, floorY - blockH), m.p(gapX - _gap / 2, floorY)),
        block);
    canvas.drawRect(
        Rect.fromPoints(m.p(gapX + _gap / 2, floorY - blockH), m.p(0.98, floorY)),
        block);
    canvas.drawLine(m.p(0.02, floorY), m.p(0.98, floorY),
        Paint()
          ..color = _line
          ..strokeWidth = m.l(0.01));
    canvas.drawCircle(m.p(0.16, floorY - _ball / 2), m.l(_ball / 2),
        Paint()..color = const Color(0xFFFFD25C));
  }
}
