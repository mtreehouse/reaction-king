import 'dart:math';

import 'package:flutter/material.dart';

import 'minigame.dart';

// 움직이는 모드와 길찾기 모드

const _line = ink;

// ───────────────────────── 부딪히는 도형 ─────────────────────────

class CollideGame extends MiniGame {
  static const _r = 0.07; // 반지름 (정사각형 좌표)

  bool _target = false;
  double _t = 0;
  // 색 도형 2개 + 회색 방해 도형 2개: (시작 위치, 속도)
  List<(Offset, Offset)> _movers = [];

  @override
  String get title => '부딪히는 도형';
  @override
  String get hint => '색깔 도형끼리 닿을 때!';
  @override
  bool get isTarget => _target;
  @override
  double get frameSeconds => 3.6;

  Offset _pos(int i) => _movers[i].$1 + _movers[i].$2 * _t;

  Offset _randVel(Random rnd) {
    final a = rnd.nextDouble() * 2 * pi;
    final s = randRange(rnd, 0.22, 0.34) * (0.8 + difficulty * 0.2);
    return Offset(cos(a) * s, sin(a) * s);
  }

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _t = 0;
    // 두 색 도형이 시각 T에 점 P에서 만나도록 역산
    final p = Offset(randRange(rnd, 0.35, 0.65), randRange(rnd, 0.35, 0.65));
    final hitT = randRange(rnd, 1.3, 2.2);
    Offset va, vb;
    do {
      va = _randVel(rnd);
      vb = _randVel(rnd);
    } while ((va - vb).distance < 0.25); // 상대 속도가 너무 느리면 다시
    final a0 = p - va * hitT;
    var b0 = p - vb * hitT;
    if (!wantTarget) {
      // 상대 속도에 수직으로 비켜서 가장 가까울 때도 닿지 않게
      final rel = vb - va;
      final perp = Offset(-rel.dy, rel.dx) / rel.distance;
      b0 += perp * (_r * 2 + 0.1) * (rnd.nextBool() ? 1 : -1);
    }
    _movers = [
      (a0, va),
      (b0, vb),
      for (var i = 0; i < 2; i++)
        (
          Offset(randRange(rnd, 0.1, 0.9), randRange(rnd, 0.1, 0.9)),
          _randVel(rnd) * 0.6,
        ),
    ];
    _target = false;
  }

  @override
  void update(double dt) {
    _t += dt;
    if (_movers.length < 2) return;
    _target = (_pos(0) - _pos(1)).distance < _r * 2;
  }

  @override
  void render(Canvas canvas, Size size) {
    final m = SquareMap(size);
    const colors = [Color(0xFFE53950), Color(0xFF1E7FE0)];
    for (var i = _movers.length - 1; i >= 0; i--) {
      final p = _pos(i);
      final color = i < 2 ? colors[i] : const Color(0xFFA0A0A0);
      canvas.drawCircle(m.p(p.dx, p.dy), m.l(_r), Paint()..color = color);
    }
  }
}

// ───────────────────────── 초록 구역 맞추기 ─────────────────────────

class AlignBarsGame extends MiniGame {
  static const _amp = 0.36; // 흔들림 폭
  double get _zone => [0.13, 0.1, 0.08, 0.06][difficulty]; // 초록 구역 반폭
  static const _omega = 2 * pi / 4.0; // 4초 주기

  bool _target = false;
  double _t = 0;
  List<double> _phase = [0, 0, 0];

  @override
  String get title => '초록 구역';
  @override
  String get hint => '막대 3개가 모두 초록 안에 있을 때!';
  @override
  bool get isTarget => _target;
  @override
  double get frameSeconds => 4.6;

  double _x(int i) => 0.5 + _amp * sin(_omega * _t + _phase[i]);

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    // 겹치게 하려면 위상을 거의 같게, 아니면 π/3씩 벌려서
    // 어느 순간에도 하나는 구역 밖에 있게 한다.
    // 시작 순간에는 막대가 구역에서 멀리 있도록 (|sin| ≥ 0.7)
    final base = pi / 2 + randRange(rnd, -0.8, 0.8) + (rnd.nextBool() ? pi : 0);
    _phase = wantTarget
        ? [for (var i = 0; i < 3; i++) base + randRange(rnd, -0.05, 0.05)]
        : ([0.0, pi / 3, 2 * pi / 3]..shuffle(rnd))
            .map((p) => base + p)
            .toList();
    _t = 0;
    _target = false;
  }

  @override
  void update(double dt) {
    _t += dt;
    _target = [0, 1, 2].every((i) => (_x(i) - 0.5).abs() < _zone);
  }

  @override
  void render(Canvas canvas, Size size) {
    final m = SquareMap(size);
    canvas.drawRect(Rect.fromPoints(m.p(0.5 - _zone, 0.08), m.p(0.5 + _zone, 0.92)),
        Paint()..color = const Color(0xFF2E9E5B).withValues(alpha: 0.6));
    for (var i = 0; i < 3; i++) {
      final y = 0.22 + i * 0.28;
      canvas.drawLine(m.p(0.06, y), m.p(0.94, y),
          Paint()
            ..color = _line.withValues(alpha: 0.25)
            ..strokeWidth = m.l(0.01));
      final x = _x(i);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: m.p(x, y), width: m.l(0.05), height: m.l(0.16)),
              Radius.circular(m.l(0.015))),
          Paint()..color = ink);
    }
  }
}

// ───────────────────────── 카운트다운 ─────────────────────────

class CountdownGame extends MiniGame {
  double get _step => [0.8, 0.65, 0.5, 0.4][difficulty];
  static const _window = 0.9;

  bool _target = false;
  bool _reachesZero = true;
  int _from = 3;
  double _t = 0;

  @override
  String get title => '카운트다운';
  @override
  String get hint => '0이 되면! (멈추면 누르지 마세요)';
  @override
  bool get isTarget => _target;
  @override
  bool get isShort => true;
  @override
  double get frameSeconds => _from * _step + _window + 0.2;

  int get _shown => max(_reachesZero ? 0 : 1, _from - (_t / _step).floor());

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _from = 3 + rnd.nextInt(3);
    _reachesZero = wantTarget; // false면 1에서 멈춘다
    _t = 0;
    _target = false;
  }

  @override
  void update(double dt) {
    _t += dt;
    _target = _reachesZero && _t >= _from * _step && _t < _from * _step + _window;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final zero = _shown == 0;
    drawText(canvas, '$_shown', size.center(Offset.zero),
        size: s * 0.55,
        color: zero ? const Color(0xFF8CFF7A) : _line,
        weight: FontWeight.w900);
  }
}

// ───────────────────────── 길찾기 공통 ─────────────────────────

/// 격자를 만들고 a→b 연결 여부가 [want]와 같아질 때까지 다시 만든다.
(List<List<bool>>, Point<int>, Point<int>) _makeGrid(
    Random rnd, int cols, int rows, double openRate, bool want,
    {required bool endsOnSides}) {
  for (var tries = 0; tries < 3000; tries++) {
    final open = List.generate(
        rows, (_) => List.generate(cols, (_) => rnd.nextDouble() < openRate));
    late Point<int> a, b;
    if (endsOnSides) {
      a = Point(0, rnd.nextInt(rows));
      b = Point(cols - 1, rnd.nextInt(rows));
    } else {
      a = Point(rnd.nextInt(cols ~/ 3), rnd.nextInt(rows));
      b = Point(cols - 1 - rnd.nextInt(cols ~/ 3), rnd.nextInt(rows));
    }
    open[a.y][a.x] = true;
    open[b.y][b.x] = true;
    if (gridConnected(open, a, b) == want) return (open, a, b);
  }
  // 거의 일어나지 않지만, 못 찾으면 직접 만든다
  final open = List.generate(rows, (_) => List.filled(cols, want));
  final a = Point(0, 0), b = Point(cols - 1, rows - 1);
  if (!want) {
    open[a.y][a.x] = true;
    open[b.y][b.x] = true;
  }
  return (open, a, b);
}

// ───────────────────────── 쥐와 치즈 ─────────────────────────

class MouseCheeseGame extends MiniGame {
  int get _cols => [7, 9, 11, 13][difficulty];
  int get _rows => [4, 5, 6, 7][difficulty];

  bool _target = false;
  List<List<bool>> _open = [];
  Point<int> _mouse = const Point(0, 0), _cheese = const Point(8, 4);

  @override
  String get title => '쥐와 치즈';
  @override
  String get hint => '쥐가 치즈까지 갈 수 있을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final (open, a, b) =
        _makeGrid(rnd, _cols, _rows, 0.64, wantTarget, endsOnSides: true);
    _open = open;
    _mouse = a;
    _cheese = b;
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final cell = min(size.width / _cols, size.height / _rows) * 0.96;
    final ox = (size.width - cell * _cols) / 2;
    final oy = (size.height - cell * _rows) / 2;
    final wall = Paint()..color = ink;
    for (var y = 0; y < _rows; y++) {
      for (var x = 0; x < _cols; x++) {
        if (_open[y][x]) continue;
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(ox + x * cell + 1, oy + y * cell + 1, cell - 2,
                    cell - 2),
                Radius.circular(cell * 0.15)),
            wall);
      }
    }
    Offset at(Point<int> p) =>
        Offset(ox + (p.x + 0.5) * cell, oy + (p.y + 0.5) * cell);
    drawText(canvas, '🐭', at(_mouse), size: cell * 0.75);
    drawText(canvas, '🧀', at(_cheese), size: cell * 0.75);
  }
}

// ───────────────────────── 땅굴 (파란 점 연결) ─────────────────────────

class DiggerGame extends MiniGame {
  int get _cols => [8, 10, 12, 14][difficulty];
  int get _rows => [5, 6, 7, 8][difficulty];

  bool _target = false;
  List<List<bool>> _open = [];
  Point<int> _a = const Point(0, 0), _b = const Point(9, 5);

  @override
  String get title => '땅굴';
  @override
  String get hint => '파란 점 두 개가 굴로 이어질 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final (open, a, b) =
        _makeGrid(rnd, _cols, _rows, 0.6, wantTarget, endsOnSides: false);
    _open = open;
    _a = a;
    _b = b;
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final cell = min(size.width / _cols, size.height / _rows) * 0.96;
    final ox = (size.width - cell * _cols) / 2;
    final oy = (size.height - cell * _rows) / 2;
    canvas.drawRect(Rect.fromLTWH(ox, oy, cell * _cols, cell * _rows),
        Paint()..color = const Color(0xFF7A4E2D));
    final tunnel = Paint()..color = const Color(0xFF241509);
    for (var y = 0; y < _rows; y++) {
      for (var x = 0; x < _cols; x++) {
        if (!_open[y][x]) continue;
        // 인접 칸과 이어 보이도록 살짝 크게
        canvas.drawRect(
            Rect.fromLTWH(ox + x * cell - 0.5, oy + y * cell - 0.5, cell + 1,
                cell + 1),
            tunnel);
      }
    }
    final dot = Paint()..color = const Color(0xFF4DA6FF);
    for (final p in [_a, _b]) {
      canvas.drawCircle(
          Offset(ox + (p.x + 0.5) * cell, oy + (p.y + 0.5) * cell),
          cell * 0.32,
          dot);
    }
  }
}
