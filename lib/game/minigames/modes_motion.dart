import 'dart:collection';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme.dart';
import 'minigame.dart';

// 움직이는 모드와 길찾기 모드.
// 좌표는 원본처럼 "짧은 축 = 320 단위"로 계산하고, 그릴 때 scale(= size.height / 320)을 곱한다.
// 원본이 pixelScale 없이 픽셀로 적은 값(가림막 높이, 막대 두께 등)도 320 기준 단위로 본다.

const _line = Color(0xFFF4F1FF);

/// 원본 GameActivity.timer는 10ms 뒤 한 번, 그 뒤로 33ms마다 시간을 확인했다.
/// 그래서 실제로 기다린 시간은 이 값으로 끊어진다.
double _effectiveDelayMs(num ms) =>
    ms <= 10 ? 10 : 10 + 33 * ((ms - 10) / 33).ceil().toDouble();

// ───────────────────────── 부딪히는 도형 (CollidingShapes) ─────────────────────────

/// 위·아래 끝에서 다각형 두 개가 서로를 향해 날아온다. 가운데는 가림막으로 가려져 있어
/// 두 도형이 가림막 뒤에서 부딪히는 순간을 짐작해 눌러야 한다.
class CollideGame extends TimedMiniGame {
  static const _radius = 50.0; // 도형 반지름 (단위)

  int _maxOffset = 40;
  int _maxSpeed = 20;
  double _zone = 70; // 가림막 높이 (단위)

  final List<int> _vertices = [3, 3];
  final List<double> _angle = [0, 0];
  final List<double> _offset = [0, 0]; // 가로 위치 (가운데 기준, 단위)
  final List<double> _y = [0, 320];
  final List<int> _speed = [0, 0]; // 원본 단위: 0.3초에 움직이는 거리
  final List<Color> _colors = [shapeColors[0], shapeColors[1]];
  bool _hasItems = false;
  double _sinceSharp = 0;
  double _revealT = -1; // 정답 연출이 시작된 뒤 흐른 초 (-1 = 연출 전)

  @override
  String get title => '부딪히는 도형';
  @override
  String get hint => '가림막 뒤에서 두 도형이 부딪힐 때!';

  // 판정 뒤: 가림막을 걷어 누른 순간 두 도형이 정말 닿았는지 보여 준다
  @override
  double get revealSeconds => 0.5;
  @override
  String? get answerText => target ? '부딪힘!' : '안 부딪힘';
  @override
  void reveal(double t) => _revealT = t;

  @override
  void init(Random rnd) {
    switch (difficulty) {
      case 0:
        _maxOffset = 30;
        _maxSpeed = 10;
        _zone = 50;
      case 1:
        _maxOffset = 40;
        _maxSpeed = 20;
        _zone = 70;
      case 2:
        _maxOffset = 50;
        _maxSpeed = 40;
        _zone = 100;
      default:
        _maxOffset = 60;
        _maxSpeed = 40;
        _zone = 150;
    }
  }

  @override
  void startRound(Random rnd) {
    _sinceSharp = 0;
    _revealT = -1;
    _setItems(rnd);
    target = false;
    timer(100);
  }

  void _setItems(Random rnd) {
    final colors = [...shapeColors]..shuffle(rnd);
    for (var i = 0; i < 2; i++) {
      _colors[i] = colors[i];
      _vertices[i] = 3 + rnd.nextInt(4);
      _angle[i] = rnd.nextDouble() * pi;
      _offset[i] =
          (rnd.nextInt(_maxOffset) * (rnd.nextInt(3) - 1)).toDouble();
    }
    // 원본에는 없는 보장: 한동안 부딪힘이 없었으면 이번 쌍은 같은 줄에서 마주 오게 한다
    if (_sinceSharp > 8) _offset[1] = _offset[0];
    _y[0] = 0;
    _y[1] = 320;
    // 원본 nextInt(maxSpeed * pixelScale - 5): pixelScale 1 기준
    final common = rnd.nextInt(20);
    _speed[0] = rnd.nextInt(_maxSpeed - 5) + 10 + common;
    _speed[1] = -(rnd.nextInt(_maxSpeed - 5) + 10 + common);
    _hasItems = true;
  }

  @override
  void onTimer(Random rnd) {
    timer(100);
    if (_y[0] > 340) _setItems(rnd);
  }

  @override
  void tick(double dt, Random rnd) {
    if (!_hasItems) return;
    for (var i = 0; i < 2; i++) {
      _y[i] += _speed[i] / 0.3 * dt;
    }
    target = _colliding();
    _sinceSharp = target ? 0 : _sinceSharp + dt;
  }

  List<Offset> _corners(int i, double cx, double scale) {
    final n = _vertices[i];
    final c = Offset(cx + _offset[i] * scale, _y[i] * scale);
    return [
      for (var k = 0; k < n; k++)
        c +
            Offset(sin(2 * pi / n * k + _angle[i]),
                    cos(2 * pi / n * k + _angle[i])) *
                (_radius * scale),
    ];
  }

  /// 원본처럼 두 다각형의 변이 하나라도 교차하면 부딪힌 것으로 본다.
  bool _colliding() {
    final a = _corners(0, 0, 1);
    final b = _corners(1, 0, 1);
    for (var i = 0; i < a.length; i++) {
      final a1 = a[i], a2 = a[(i + 1) % a.length];
      for (var j = 0; j < b.length; j++) {
        if (_segmentsCross(a1, a2, b[j], b[(j + 1) % b.length])) return true;
      }
    }
    return false;
  }

  static bool _segmentsCross(Offset p1, Offset p2, Offset p3, Offset p4) {
    var d = (p4.dy - p3.dy) * (p2.dx - p1.dx) - (p4.dx - p3.dx) * (p2.dy - p1.dy);
    var u = (p4.dx - p3.dx) * (p1.dy - p3.dy) - (p4.dy - p3.dy) * (p1.dx - p3.dx);
    var v = (p2.dx - p1.dx) * (p1.dy - p3.dy) - (p2.dy - p1.dy) * (p1.dx - p3.dx);
    if (d == 0) {
      if (u != 0 || v != 0) return false;
      // 한 직선 위: 구간이 겹치는지
      final useY = p1.dx == p2.dx && p3.dx == p4.dx;
      double k(Offset p) => useY ? p.dy : p.dx;
      final lo1 = min(k(p1), k(p2)), hi1 = max(k(p1), k(p2));
      final lo2 = min(k(p3), k(p4)), hi2 = max(k(p3), k(p4));
      return lo1 <= hi2 && lo2 <= hi1;
    }
    if (d < 0) {
      d = -d;
      u = -u;
      v = -v;
    }
    return u >= 0 && u <= d && v >= 0 && v <= d;
  }

  /// 두 도형이 닿은 곳(교차하는 변의 교점 평균, 단위). 교점을 못 구하면 두 중심의 가운데.
  Offset _contactPoint() {
    final a = _corners(0, 0, 1);
    final b = _corners(1, 0, 1);
    var sum = Offset.zero;
    var n = 0;
    for (var i = 0; i < a.length; i++) {
      final p1 = a[i], p2 = a[(i + 1) % a.length];
      for (var j = 0; j < b.length; j++) {
        final p3 = b[j], p4 = b[(j + 1) % b.length];
        if (!_segmentsCross(p1, p2, p3, p4)) continue;
        final d = (p4.dy - p3.dy) * (p2.dx - p1.dx) -
            (p4.dx - p3.dx) * (p2.dy - p1.dy);
        if (d == 0) continue;
        final u = (p4.dx - p3.dx) * (p1.dy - p3.dy) -
            (p4.dy - p3.dy) * (p1.dx - p3.dx);
        sum += p1 + (p2 - p1) * (u / d);
        n++;
      }
    }
    if (n > 0) return sum / n.toDouble();
    return Offset((_offset[0] + _offset[1]) / 2, (_y[0] + _y[1]) / 2);
  }

  @override
  void render(Canvas canvas, Size size) {
    if (!_hasItems) return;
    final s = size.height / 320;
    // 정답 연출: 가림막을 0.35초 동안 걷어 낸다
    final cover =
        _revealT < 0 ? 1.0 : 1 - (_revealT / 0.35).clamp(0.0, 1.0);
    for (var i = 0; i < 2; i++) {
      // 위·아래 가장자리에 가까우면 흐리게 (원본과 같음)
      final alpha = (min(_y[i], 320 - _y[i]) * 4 / 255).clamp(0.0, 1.0);
      if (alpha <= 0) continue;
      final pts = _corners(i, size.width / 2, s);
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(
          path, Paint()..color = _colors[i].withValues(alpha: alpha));
      canvas.drawPath(
          path,
          Paint()
            ..color = AppColors.bg1.withValues(alpha: alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * s);
    }
    // 가운데 가림막: 판 가로 전체, 높이는 난이도별
    final zone = Rect.fromLTRB(
        3, (160 - _zone / 2) * s, size.width - 3, (160 + _zone / 2) * s);
    final rr = RRect.fromRectAndRadius(zone, Radius.circular(6 * s));
    if (cover > 0) {
      canvas.drawRRect(
          rr, Paint()..color = const Color(0xFF2C2560).withValues(alpha: cover));
      canvas.drawRRect(
          rr,
          Paint()
            ..color = AppColors.bg1.withValues(alpha: cover)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * s);
    }
    if (_revealT < 0) return;
    // 가림막이 있던 자리는 옅은 테두리로 남긴다
    canvas.drawRRect(
        rr,
        Paint()
          ..color = _line.withValues(alpha: 0.35 * (1 - cover))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * s);
    if (!target) return;
    // 닿았으면 두 도형 테두리를 노랗게, 닿은 곳에 고리를 퍼뜨린다
    final glow = (_revealT / 0.25).clamp(0.0, 1.0);
    const hit = Color(0xFFFFD54F);
    for (var i = 0; i < 2; i++) {
      canvas.drawPath(
          Path()..addPolygon(_corners(i, size.width / 2, s), true),
          Paint()
            ..color = hit.withValues(alpha: glow)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5 * s);
    }
    final p = _contactPoint();
    final c = Offset(size.width / 2 + p.dx * s, p.dy * s);
    final pulse = (_revealT * 1.6) % 1;
    canvas.drawCircle(
        c,
        (8 + 22 * pulse) * s,
        Paint()
          ..color = hit.withValues(alpha: glow * (1 - pulse))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * s);
    canvas.drawCircle(c, 5 * s, Paint()..color = hit.withValues(alpha: glow));
  }
}

// ───────────────────────── 초록 구역 (AlignedLines) ─────────────────────────

/// 판을 가로로 나눈 레인마다 가로 막대들이 일정한 간격으로 흘러간다(레인마다 속도·간격이 다름).
/// 모든 레인에서 막대 하나가 가운데 초록 띠 안에 들어와 있을 때 누른다.
class AlignBarsGame extends MiniGame {
  static const _length = 320.0; // 흐르는 방향 길이 (단위)
  static const _barWidth = 15.0;

  int _lanes = 3;
  double _zoneWidth = 40;
  int _maxLaneSpeed = 15;

  double _time = 0; // 원본 프레임 수 (30fps)
  List<int> _speed = [];
  List<int> _density = [];
  List<double> _position = [];
  double _revealT = -1; // 정답 연출이 시작된 뒤 흐른 초 (-1 = 연출 전)

  @override
  String get title => '초록 구역';
  @override
  String get hint => '모든 줄의 막대가 초록 띠 안에 들어올 때!';

  @override
  bool get isTarget => _speed.isNotEmpty && _aligned(_time);

  // 판정 뒤: 띠 밖에 있던 줄의 막대를 빨갛게 표시한다
  @override
  double get revealSeconds => 0.5;
  @override
  String? get answerText {
    if (_speed.isEmpty) return null;
    var inside = 0;
    for (var i = 0; i < _lanes; i++) {
      if (_laneAligned(i, _time)) inside++;
    }
    return '초록 띠 안: $inside / $_lanes줄';
  }

  @override
  void reveal(double t) => _revealT = t;

  @override
  void init(Random rnd) {
    _time = 0;
    switch (difficulty) {
      case 0:
        _lanes = 2;
        _zoneWidth = 50;
        _maxLaneSpeed = 10;
      case 1:
        _lanes = 3;
        _zoneWidth = 40;
        _maxLaneSpeed = 15;
      case 2:
        _lanes = 4;
        _zoneWidth = 40;
        _maxLaneSpeed = 15;
      default:
        _lanes = 5;
        _zoneWidth = 40;
        _maxLaneSpeed = 20;
    }
  }

  // 원본 판정: 막대 위치가 [160 - zone/2 + 7, 160 + zone/2 - 7] 안 (정수 나눗셈 그대로)
  double get _lo =>
      (_length ~/ 2 - _zoneWidth ~/ 2 + _barWidth ~/ 2).toDouble();
  double get _hi =>
      (_length ~/ 2 + _zoneWidth ~/ 2 - _barWidth ~/ 2).toDouble();

  double _spacing(int i) => _density[i] * 20.0;

  double _firstPos(int i, double time) =>
      (time * _speed[i] / 5 + _position[i]) % _spacing(i);

  bool _laneAligned(int i, double time) {
    final sp = _spacing(i);
    final p0 = _firstPos(i, time);
    final first = p0 + ((_lo - p0) / sp).ceil() * sp;
    return first <= _hi && first < _length;
  }

  bool _aligned(double time) {
    for (var i = 0; i < _lanes; i++) {
      if (!_laneAligned(i, time)) return false;
    }
    return true;
  }

  /// [from] 이후 [frames] 프레임 안에 모두 맞는 때가 3프레임(0.1초) 이상 이어지는지
  bool _alignsWithin(double from, double frames) {
    var run = 0;
    for (var t = from; t <= from + frames; t += 0.5) {
      run = _aligned(t) ? run + 1 : 0;
      if (run >= 6) return true;
    }
    return false;
  }

  void _roll(Random rnd) {
    _speed = [];
    for (var i = 0; i < _lanes; i++) {
      int sp;
      do {
        sp = rnd.nextInt(_maxLaneSpeed - 4) + 4;
      } while (_speed.contains(sp));
      _speed.add(sp);
    }
    _density = [for (var i = 0; i < _lanes; i++) rnd.nextInt(5) + 2];
    _position = List.filled(_lanes, 0.0);
  }

  @override
  void startRound(Random rnd) {
    _revealT = -1;
    // 원본: 판마다 레인 속도·간격을 새로 뽑는다(시작 위치는 모두 0).
    // 보장: 지금은 맞지 않고, 15초(450프레임) 안에 0.1초 이상 맞는 때가 오는 조합만 쓴다.
    for (var tries = 0; tries < 60; tries++) {
      _roll(rnd);
      if (!_aligned(_time) && _alignsWithin(_time, 450)) return;
    }
    // 그래도 없으면 레인 시작 위치를 옮겨 3~12초 뒤에 맞게 만든다
    _roll(rnd);
    for (var tries = 0; tries < 100; tries++) {
      final at = _time + randRange(rnd, 3, 12) * 30;
      final mid = (_lo + _hi) / 2;
      for (var i = 0; i < _lanes; i++) {
        _position[i] = (mid - at * _speed[i] / 5) % _spacing(i);
      }
      if (!_aligned(_time)) return;
    }
  }

  @override
  void update(double dt, Random rnd) {
    _time += dt * 30;
  }

  @override
  void render(Canvas canvas, Size size) {
    if (_speed.isEmpty) return;
    final s = size.height / 320;
    final w = size.width;
    // 초록 띠
    canvas.drawRect(
        Rect.fromLTRB(3, (_length / 2 - _zoneWidth / 2) * s, w - 3,
            (_length / 2 + _zoneWidth / 2) * s),
        Paint()..color = const Color(0xFF2E9E5B).withValues(alpha: 0.75));
    final laneW = (w - 10) / _lanes;
    // 정답 연출: 띠 밖 줄은 빨갛게, 띠 안 줄의 막대는 흰 테두리로
    final show = _revealT < 0 ? 0.0 : (_revealT / 0.3).clamp(0.0, 1.0);
    const bad = Color(0xFFFF4D5E);
    for (var i = 0; i < _lanes; i++) {
      final left = 5 + i * laneW;
      if (i > 0) {
        canvas.drawLine(
            Offset(left, 0),
            Offset(left, size.height),
            Paint()
              ..color = _line.withValues(alpha: 0.08)
              ..strokeWidth = 1);
      }
      final inside = show > 0 && _laneAligned(i, _time);
      if (show > 0 && !inside) {
        canvas.drawRect(Rect.fromLTWH(left, 0, laneW, size.height),
            Paint()..color = bad.withValues(alpha: 0.18 * show));
      }
      final sp = _spacing(i);
      // 띠 가운데에 가장 가까운 막대 (연출에서 강조할 막대)
      var nearest = _firstPos(i, _time);
      for (var p = nearest; p < _length; p += sp) {
        if ((p - _length / 2).abs() < (nearest - _length / 2).abs()) {
          nearest = p;
        }
      }
      for (var p = _firstPos(i, _time); p < _length; p += sp) {
        final alpha = (min(p, _length - p) * 2 / 255).clamp(0.0, 1.0);
        if (alpha <= 0) continue;
        // 판정과 그림이 맞도록 막대의 가운데를 위치에 둔다
        final bar = RRect.fromRectAndRadius(
            Rect.fromLTWH(
                left + 2, (p - _barWidth / 2) * s, laneW - 4, _barWidth * s),
            Radius.circular(3 * s));
        var color = const Color(0xFFFFD25C);
        if (show > 0 && !inside) color = Color.lerp(color, bad, show)!;
        canvas.drawRRect(bar, Paint()..color = color.withValues(alpha: alpha));
        if (show > 0 && inside && p == nearest) {
          canvas.drawRRect(
              bar,
              Paint()
                ..color = Colors.white.withValues(alpha: show)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.5 * s);
        }
      }
    }
  }
}

// ───────────────────────── 카운트다운 (Countdown) ─────────────────────────

/// 남은 초가 줄어들다가 일정 시점부터 '?'로 가려진다. 속으로 세다가 0이 된 뒤에 누른다.
/// 0 전에 누르면 실점, 0이 지난 뒤에는 누가 누를 때까지 계속 정답이다.
class CountdownGame extends TimedMiniGame {
  int _blindMs = 1000;
  int _totalMs = 5000;
  double _elapsedMs = 0;
  bool _running = false;

  @override
  String get title => '카운트다운';
  @override
  String get hint => '?가 나와도 속으로 세다가 0이 지나면!';

  double _revealT = -1; // 정답 연출이 시작된 뒤 흐른 초 (-1 = 연출 전)

  // 원본은 0이 되기 4ms 전에 누른 것까지 정답으로 쳤다
  @override
  bool get isTarget => target || (_running && _elapsedMs >= _totalMs - 4);

  /// 누른 순간 '?' 뒤에 있던 실제 숫자 (0이 지났으면 0)
  int get _realCount {
    final left = _totalMs - _elapsedMs;
    return isTarget ? 0 : (left / 1000).ceil();
  }

  // 판정 뒤: '?' 자리에 실제 숫자를 띄우고, 0까지 남은(지난) 시간을 글자로 알려 준다
  @override
  double get revealSeconds => 0.5;
  @override
  String? get answerText {
    if (!_running) return null;
    final left = _totalMs - _elapsedMs;
    if (isTarget) {
      return '0 지나고 ${(max(0.0, -left) / 1000).toStringAsFixed(1)}초';
    }
    return '아직 $_realCount (0까지 ${(left / 1000).toStringAsFixed(1)}초)';
  }

  @override
  void reveal(double t) => _revealT = t;

  @override
  void startRound(Random rnd) {
    switch (difficulty) {
      case 0:
        _totalMs = (rnd.nextInt(4) + 5) * 1000;
        _blindMs = 1000;
      case 1:
        _blindMs = rnd.nextInt(4) * 1000 + 2000;
        _totalMs = (_blindMs ~/ 1000 + rnd.nextInt(3) + 3) * 1000;
      case 2:
        _blindMs = rnd.nextInt(5000) + 5000;
        _totalMs = (_blindMs ~/ 1000 + rnd.nextInt(4) + 3) * 1000;
      default:
        _blindMs = rnd.nextInt(5000) + 8000;
        _totalMs = (_blindMs ~/ 1000 + rnd.nextInt(2) + 3) * 1000;
    }
    _elapsedMs = 0;
    _running = true;
    _revealT = -1;
    target = false;
    timer(_totalMs); // 원본도 진행 막대는 그리지 않는다
  }

  @override
  void onTimer(Random rnd) {
    target = true; // 누를 때까지 계속 정답
  }

  @override
  void tick(double dt, Random rnd) {
    if (_running) _elapsedMs += dt * 1000;
  }

  @override
  void render(Canvas canvas, Size size) {}

  @override
  void renderFacing(Canvas canvas, Size size) {
    if (!_running) return;
    final left = _totalMs - _elapsedMs;
    const orange = Color(0xFFFF9A3D);
    if (_revealT >= 0) {
      // 정답 연출: '?'를 실제 숫자로 바꿔 튀어나오게 한다.
      // 아래쪽 가장자리는 결과 글자가 덮으므로 판 가운데 쪽에 그린다.
      final k = (_revealT / 0.3).clamp(0.0, 1.0);
      final pop = 1 + 0.35 * sin(k * pi);
      final fontSize = 65 * size.width / 320;
      final y = max(fontSize * 0.6,
          min(size.height / 2, size.height - 120 - fontSize * 0.55));
      final color = isTarget ? const Color(0xFF5BE37D) : const Color(0xFFFF4D5E);
      drawText(canvas, '$_realCount', Offset(size.width / 2, y),
          size: fontSize * pop,
          color: color.withValues(alpha: max(0.25, k)),
          weight: FontWeight.w900);
      return;
    }
    String text;
    Color color;
    if (left < _blindMs) {
      text = '?';
      color = orange;
    } else {
      text = '${(left / 1000).ceil()}';
      // 원본처럼 1초마다 주황→노랑으로 깜빡인다
      final t = ((left ~/ 50) % 20) / 19;
      color = Color.lerp(orange, AppColors.players[2], t)!;
    }
    final fontSize = 65 * size.width / 320;
    drawText(canvas, text,
        Offset(size.width / 2, max(size.height / 2, size.height - fontSize * 0.8)),
        size: fontSize, color: color, weight: FontWeight.w900);
  }
}

// ───────────────────────── 쥐와 치즈 (MouseCheese) ─────────────────────────

/// 4×4 길 타일 미로. 타일마다 출입구 6개(왼1·위2·위3·오른4·아래5·아래6)를 둘씩 이어 둔다.
/// 위·아래 테두리에서는 길이 U자로 되돌아온다. 왼쪽 쥐에서 출발한 길이 오른쪽 치즈에
/// 닿으면 정답. 미로는 정해진 시간마다 바뀐다.
class MouseCheeseGame extends TimedMiniGame {
  static const _cols = 4, _rows = 4;
  static const _tileW = 60.0, _tileH = 40.0, _sideW = 30.0, _edgeH = 10.0;

  int _roundDelay = 5000;
  // _tiles[x][y] = 출입구 6개를 [a,b, c,d, e,f] 쌍으로 나열
  List<List<List<int>>> _tiles = [];
  int _mazeIn = 0, _mazeOut = 0;
  double _sinceTarget = 0;
  double _revealT = -1; // 정답 연출이 시작된 뒤 흐른 초 (-1 = 연출 전)

  @override
  String get title => '쥐와 치즈';
  @override
  String get hint => '쥐가 길을 따라 치즈까지 갈 수 있을 때!';

  // 판정 뒤: 쥐가 실제로 가는 길을 1초 동안 그려 치즈에 닿는지(막히는지) 보여 준다
  static const _walkSeconds = 1.0;
  @override
  double get revealSeconds => _walkSeconds + 0.2;
  @override
  String? get answerText {
    if (_tiles.isEmpty) return null;
    return _route().$2 == _mazeOut ? '길 있음 · 치즈 도착' : '길 막힘 · 치즈에 못 감';
  }

  @override
  void reveal(double t) => _revealT = t;

  @override
  void init(Random rnd) {
    _roundDelay = switch (difficulty) {
      0 => 8000,
      1 => 5000,
      2 => 3000,
      _ => 2000,
    };
  }

  @override
  void startRound(Random rnd) {
    _sinceTarget = 0;
    _revealT = -1;
    // 판 시작은 정답이 아닌 미로로
    target = _createMaze(rnd, allowCorrect: false);
    timer(_roundDelay, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    // 원본에는 없는 보장: 다음 미로가 끝날 때 18초를 넘기면 이번엔 정답 미로
    final force = _sinceTarget + _roundDelay / 1000 > 18;
    target = _createMaze(rnd, forceCorrect: force);
    if (target) _sinceTarget = 0;
    timer(_roundDelay, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _sinceTarget += dt;
  }

  // 출입구 1~6 중 아직 안 쓴 것을 2~6에서 무작위로 (원본 nextFreeInt)
  int _nextFree(Random rnd, List<int> used) {
    int v;
    do {
      v = rnd.nextInt(5) + 2;
    } while (used.contains(v));
    return v;
  }

  // 안 쓴 것 중 가장 작은 번호 (원본 nextLowestInt)
  int _nextLowest(List<int> used) {
    var v = 1;
    while (used.contains(v)) {
      v++;
    }
    return v;
  }

  List<int> _randomTile(Random rnd) {
    final t = <int>[1];
    t.add(_nextFree(rnd, t));
    t.add(_nextLowest(t));
    t.add(_nextFree(rnd, t));
    t.add(_nextLowest(t));
    t.add(_nextFree(rnd, t));
    return t;
  }

  static int _partner(List<int> tile, int gate) {
    final i = tile.indexOf(gate);
    return tile[i ^ 1];
  }

  /// [row] 왼쪽에서 들어간 길을 따라간다. (거친 타일 수, 오른쪽으로 나간 줄 또는 -1)
  (int, int) _trace(int row) {
    var x = 0, y = row, gate = 1, steps = 0;
    while (x >= 0 && x < _cols) {
      steps++;
      switch (_partner(_tiles[x][y], gate)) {
        case 1:
          x--;
          gate = 4;
        case 2:
          y--;
          gate = 6;
        case 3:
          y--;
          gate = 5;
        case 4:
          x++;
          gate = 1;
        case 5:
          y++;
          gate = 3;
        default:
          y++;
          gate = 2;
      }
      // 위·아래 테두리: 같은 타일의 옆 출입구로 되돌아온다
      if (y >= _rows) {
        gate += 3;
        y--;
      }
      if (y < 0) {
        gate -= 3;
        y++;
      }
    }
    return (steps, x >= _cols ? y : -1);
  }

  /// 쥐([_mazeIn])에서 출발한 길을 조각 단위로 따라간다. [_trace]와 같은 규칙.
  /// 조각: (종류 0 = 타일 안 길, 1 = 위 테두리 U자, 2 = 아래 테두리 U자, 타일 x, 타일 y, 들어온 출입구, 나간 출입구).
  /// 반환: (조각들, 오른쪽으로 나간 줄 또는 -1, 마지막 줄)
  (List<(int, int, int, int, int)>, int, int) _route() {
    final pieces = <(int, int, int, int, int)>[];
    var x = 0, y = _mazeIn, gate = 1;
    while (x >= 0 && x < _cols) {
      final out = _partner(_tiles[x][y], gate);
      pieces.add((0, x, y, gate, out));
      final tx = x;
      switch (out) {
        case 1:
          x--;
          gate = 4;
        case 2:
          y--;
          gate = 6;
        case 3:
          y--;
          gate = 5;
        case 4:
          x++;
          gate = 1;
        case 5:
          y++;
          gate = 3;
        default:
          y++;
          gate = 2;
      }
      if (y >= _rows) {
        gate += 3;
        y--;
        pieces.add((2, tx, y, out, gate));
      }
      if (y < 0) {
        gate -= 3;
        y++;
        pieces.add((1, tx, y, out, gate));
      }
    }
    return (pieces, x >= _cols ? y : -1, y);
  }

  /// 미로를 만들고 치즈 위치를 정한다. 정답 미로면 true.
  bool _createMaze(Random rnd,
      {bool allowCorrect = true, bool forceCorrect = false}) {
    // 오른쪽으로 빠져나가는 길 중 가장 긴 것이 10칸 이상인 미로만 쓴다 (원본 isGoodMaze)
    late List<(int, int)> paths;
    var best = -1;
    while (true) {
      _tiles = [
        for (var x = 0; x < _cols; x++)
          [for (var y = 0; y < _rows; y++) _randomTile(rnd)],
      ];
      paths = [for (var y = 0; y < _rows; y++) _trace(y)];
      best = -1;
      for (var y = 0; y < _rows; y++) {
        if (paths[y].$2 < 0) continue;
        if (best < 0 || paths[y].$1 >= paths[best].$1) best = y;
      }
      if (best >= 0 && paths[best].$1 > 9) break;
    }
    _mazeIn = best;
    final correctOut = paths[best].$2;

    var roll = rnd.nextInt(10);
    if (forceCorrect) roll = 9;
    if (!allowCorrect && roll >= 6) roll = rnd.nextInt(6);

    if (roll >= 6) {
      _mazeOut = correctOut; // 40%: 정답
      return true;
    }
    // 2~5 (40%): 다른 입구에서 오는 길의 끝에 치즈 (그럴듯한 오답)
    // 0~1 (20%): 아무 줄에나 치즈
    // 원본 가짜 출구 계산은 오른쪽으로 안 나가는 줄을 고를 때가 있어(치즈가 사라짐),
    // 그런 경우는 무작위 오답으로 대신한다.
    final fakes = [
      for (var y = 0; y < _rows; y++)
        if (y != best && paths[y].$2 >= 0) paths[y].$2,
    ];
    if (roll >= 2 && fakes.isNotEmpty) {
      _mazeOut = pick(rnd, fakes);
    } else {
      int out;
      do {
        out = rnd.nextInt(_rows);
      } while (out == correctOut);
      _mazeOut = out;
    }
    return false;
  }

  static const _gatePos = {
    1: Offset(0, 20),
    2: Offset(20, 0),
    3: Offset(40, 0),
    4: Offset(60, 20),
    5: Offset(40, 40),
    6: Offset(20, 40),
  };
  static const _gateDir = {
    1: Offset(1, 0),
    2: Offset(0, 1),
    3: Offset(0, 1),
    4: Offset(-1, 0),
    5: Offset(0, -1),
    6: Offset(0, -1),
  };

  @override
  void render(Canvas canvas, Size size) {
    if (_tiles.isEmpty) return;
    // 원본처럼 미로는 세워서(휴대폰 세로 방향으로) 그린다
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-pi / 2);
    final fw = size.height, fh = size.width; // 세운 판의 가로·세로
    canvas.translate(-fw / 2, -fh / 2);

    // 쥐 칸 30 + 타일 4×60 + 치즈 칸 30 = 300단위 (짧은 축 320 안)
    final totalH = _edgeH * 2 + _tileH * _rows;
    final u = min(fw / 320, fh / (totalH + 10));
    final ox = (fw - _tileW * _cols * u) / 2;
    final oy = (fh - _tileH * _rows * u) / 2;

    canvas.drawRect(
        Rect.fromLTWH(ox, oy - _edgeH * u, _tileW * _cols * u, totalH * u),
        Paint()..color = const Color(0xFF221B4F));

    final track = Paint()
      ..color = _line.withValues(alpha: 0.92)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * u
      ..strokeCap = StrokeCap.round;

    Offset at(int x, int y, Offset local) =>
        Offset(ox + (x * _tileW + local.dx) * u, oy + (y * _tileH + local.dy) * u);

    for (var x = 0; x < _cols; x++) {
      for (var y = 0; y < _rows; y++) {
        final t = _tiles[x][y];
        for (var k = 0; k < 6; k += 2) {
          final a = t[k], b = t[k + 1];
          final pa = at(x, y, _gatePos[a]!), pb = at(x, y, _gatePos[b]!);
          final reach = 18 * u;
          final path = Path()
            ..moveTo(pa.dx, pa.dy)
            ..cubicTo(
                pa.dx + _gateDir[a]!.dx * reach,
                pa.dy + _gateDir[a]!.dy * reach,
                pb.dx + _gateDir[b]!.dx * reach,
                pb.dy + _gateDir[b]!.dy * reach,
                pb.dx,
                pb.dy);
          canvas.drawPath(path, track);
        }
      }
      // 위·아래 테두리의 U자 길
      for (final top in [true, false]) {
        final y = top ? 0 : _rows;
        final l = at(x, y, const Offset(20, 0)), r = at(x, y, const Offset(40, 0));
        final bulge = (top ? -_edgeH : _edgeH) * 0.9 * u;
        canvas.drawPath(
            Path()
              ..moveTo(l.dx, l.dy)
              ..cubicTo(l.dx, l.dy + bulge, r.dx, r.dy + bulge, r.dx, r.dy),
            track);
      }
    }

    // 왼쪽 쥐 칸, 오른쪽 치즈 칸. 나머지 줄은 막다른 길
    final stub = Paint()
      ..color = _line.withValues(alpha: 0.45)
      ..strokeWidth = 4 * u
      ..strokeCap = StrokeCap.round;
    for (var y = 0; y < _rows; y++) {
      final cy = oy + (y + 0.5) * _tileH * u;
      final lx = ox, rx = ox + _tileW * _cols * u;
      if (y == _mazeIn) {
        canvas.drawLine(Offset(lx - 8 * u, cy), Offset(lx, cy), track);
        drawText(canvas, '🐭', Offset(lx - _sideW / 2 * u, cy), size: 24 * u);
      } else {
        canvas.drawLine(Offset(lx - 10 * u, cy), Offset(lx, cy), stub);
        canvas.drawCircle(Offset(lx - 10 * u, cy), 4 * u,
            Paint()..color = _line.withValues(alpha: 0.45));
      }
      if (y == _mazeOut) {
        canvas.drawLine(Offset(rx, cy), Offset(rx + 8 * u, cy), track);
        drawText(canvas, '🧀', Offset(rx + _sideW / 2 * u, cy), size: 24 * u);
      } else {
        canvas.drawLine(Offset(rx, cy), Offset(rx + 10 * u, cy), stub);
        canvas.drawCircle(Offset(rx + 10 * u, cy), 4 * u,
            Paint()..color = _line.withValues(alpha: 0.45));
      }
    }
    if (_revealT >= 0) _drawRoute(canvas, at, u, ox, oy);
    canvas.restore();
  }

  /// 정답 연출: 쥐가 가는 길을 앞에서부터 그려 나간다. 치즈에 닿으면 초록, 아니면 빨강.
  void _drawRoute(Canvas canvas, Offset Function(int, int, Offset) at, double u,
      double ox, double oy) {
    final (pieces, exitRow, lastRow) = _route();
    final ok = exitRow >= 0 && exitRow == _mazeOut;
    final color = ok ? const Color(0xFF5BE37D) : const Color(0xFFFF4D5E);
    final lx = ox, rx = ox + _tileW * _cols * u;
    double rowY(int y) => oy + (y + 0.5) * _tileH * u;

    // 쥐 칸 → 타일 길 → 오른쪽(또는 왼쪽) 끝까지 한 줄로 이은 경로
    final path = Path()
      ..moveTo(lx - 8 * u, rowY(_mazeIn))
      ..lineTo(lx, rowY(_mazeIn));
    final reach = 18 * u;
    for (final (kind, x, y, a, b) in pieces) {
      if (kind == 0) {
        final pa = at(x, y, _gatePos[a]!), pb = at(x, y, _gatePos[b]!);
        path
          ..lineTo(pa.dx, pa.dy)
          ..cubicTo(
              pa.dx + _gateDir[a]!.dx * reach,
              pa.dy + _gateDir[a]!.dy * reach,
              pb.dx + _gateDir[b]!.dx * reach,
              pb.dy + _gateDir[b]!.dy * reach,
              pb.dx,
              pb.dy);
      } else {
        final top = kind == 1;
        final ey = top ? 0 : _rows;
        final f = at(x, ey, Offset(_gatePos[a]!.dx, 0));
        final g = at(x, ey, Offset(_gatePos[b]!.dx, 0));
        final bulge = (top ? -_edgeH : _edgeH) * 0.9 * u;
        path.cubicTo(f.dx, f.dy + bulge, g.dx, g.dy + bulge, g.dx, g.dy);
      }
    }
    final Offset end;
    if (exitRow >= 0) {
      end = Offset(rx + (ok ? 8 : 10) * u, rowY(exitRow));
      path.lineTo(end.dx, end.dy);
    } else {
      end = Offset(lx - 10 * u, rowY(lastRow));
      path.lineTo(end.dx, end.dy);
    }

    final k = (_revealT / _walkSeconds).clamp(0.0, 1.0);
    final glow = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11 * u
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5 * u
      ..strokeCap = StrokeCap.round;
    for (final m in path.computeMetrics()) {
      final shown = m.extractPath(0, m.length * k);
      canvas.drawPath(shown, glow);
      canvas.drawPath(shown, line);
      final head = m.getTangentForOffset(m.length * k)?.position;
      if (head != null && k < 1) {
        canvas.drawCircle(head, 6 * u, Paint()..color = Colors.white);
        canvas.drawCircle(head, 4 * u, Paint()..color = color);
      }
    }
    if (k < 1) return;
    // 길 끝: 치즈면 고리가 퍼지고, 막다른 길이면 X 표시
    final pulse = ((_revealT - _walkSeconds) * 1.4) % 1;
    if (ok) {
      canvas.drawCircle(
          end + Offset(_sideW / 2 * u - 8 * u, 0),
          (12 + 12 * pulse) * u,
          Paint()
            ..color = color.withValues(alpha: 1 - pulse)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 * u);
    } else {
      final cross = Paint()
        ..color = color
        ..strokeWidth = 4 * u
        ..strokeCap = StrokeCap.round;
      final d = 7 * u;
      canvas.drawLine(end - Offset(d, d), end + Offset(d, d), cross);
      canvas.drawLine(end - Offset(d, -d), end + Offset(d, -d), cross);
    }
  }
}

// ───────────────────────── 땅굴 (Digger) ─────────────────────────

/// 21×31 칸 땅에서 벽을 하나씩 허물어 가며(크루스칼 미로) 굴이 자란다.
/// 허물 벽은 주로 두 파란 칸(시작·끝)과 이어진 굴에 붙은 것을 고르므로 두 굴이 서로를 향해 파 들어간다.
/// 두 파란 칸이 굴로 이어진 순간부터 정답이고, 한 번 이어지면 계속 정답이다.
class DiggerGame extends MiniGame {
  static const _rows = 21, _cols = 31; // 원본 gridX, gridY
  static const _wall = 1;

  int _minFreq = 20;
  int _changeFrequency = 200;

  // 0 이하: 굴(같은 수 = 이어진 굴), 1: 벽
  List<List<int>> _maze = [];
  List<int> _wallRow = [], _wallCol = [];
  int _wallTotal = 0;
  int _wallCt = 0;
  int _delayMs = 20;
  double _waitMs = 0;
  double _elapsed = 0;
  double _revealT = -1; // 정답 연출이 시작된 뒤 흐른 초 (-1 = 연출 전)
  List<(int, int)>? _revealRoute; // 연출에서 그릴 길 (판정 순간의 땅 기준)

  @override
  String get title => '땅굴';
  @override
  String get hint => '파란 점 두 개가 굴로 이어질 때!';

  @override
  bool get isTarget =>
      _maze.isNotEmpty && _maze[1][1] == _maze[_rows - 2][_cols - 2];

  // 판정 뒤: 두 파란 점을 잇는 굴을 따라 길을 그린다.
  // 안 이어졌으면 벽을 가장 적게 허무는 길을 그리고, 막고 있는 벽을 빨갛게 표시한다.
  static const _walkSeconds = 1.0;
  @override
  double get revealSeconds => _walkSeconds + 0.2;
  @override
  String? get answerText {
    if (_maze.isEmpty) return null;
    if (isTarget) return '이어짐!';
    final walls =
        _route().where((p) => _maze[p.$1][p.$2] == _wall).length;
    return '안 이어짐 · 막힌 벽 $walls개';
  }

  @override
  void reveal(double t) {
    _revealT = t;
    _revealRoute ??= _route();
  }

  /// 시작 칸에서 끝 칸까지 허물어야 하는 벽이 가장 적은 길 (0-1 BFS).
  /// 굴은 나무 모양이라 이어져 있으면 굴만 지나는 하나뿐인 길이 나온다.
  /// 기둥(짝수·짝수 칸)과 바깥 테두리는 원래 허물 수 없으므로 지나지 않는다.
  List<(int, int)> _route() {
    const start = (1, 1);
    const goal = (_rows - 2, _cols - 2);
    final dist = List.generate(_rows, (_) => List.filled(_cols, 1 << 30));
    final prev = List.generate(
        _rows, (_) => List<(int, int)?>.filled(_cols, null));
    final queue = ListQueue<(int, int)>()..add(start);
    dist[start.$1][start.$2] = 0;
    while (queue.isNotEmpty) {
      final (r, c) = queue.removeFirst();
      if ((r, c) == goal) break;
      for (final (dr, dc) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nr = r + dr, nc = c + dc;
        if (nr <= 0 || nc <= 0 || nr >= _rows - 1 || nc >= _cols - 1) continue;
        final wall = _maze[nr][nc] == _wall;
        if (wall && nr.isEven && nc.isEven) continue;
        final w = wall ? 1 : 0;
        final nd = dist[r][c] + w;
        if (nd >= dist[nr][nc]) continue;
        dist[nr][nc] = nd;
        prev[nr][nc] = (r, c);
        if (w == 0) {
          queue.addFirst((nr, nc));
        } else {
          queue.addLast((nr, nc));
        }
      }
    }
    final route = <(int, int)>[];
    (int, int)? p = goal;
    while (p != null) {
      route.add(p);
      p = prev[p.$1][p.$2];
    }
    return route.reversed.toList();
  }

  @override
  void init(Random rnd) {
    switch (difficulty) {
      case 0:
        _minFreq = 25;
        _changeFrequency = 300;
      case 1:
        _minFreq = 20;
        _changeFrequency = 200;
      case 2:
        _minFreq = 10;
        _changeFrequency = 130;
      default:
        _minFreq = 3;
        _changeFrequency = 55;
    }
  }

  @override
  void startRound(Random rnd) {
    _maze = List.generate(_rows, (_) => List.filled(_cols, _wall));
    _wallRow = [];
    _wallCol = [];
    var id = 0;
    for (var r = 1; r < _rows - 1; r += 2) {
      for (var c = 1; c < _cols - 1; c += 2) {
        id++;
        _maze[r][c] = -id;
        if (r < _rows - 2) {
          _wallRow.add(r + 1);
          _wallCol.add(c);
        }
        if (c < _cols - 2) {
          _wallRow.add(r);
          _wallCol.add(c + 1);
        }
      }
    }
    _wallTotal = _wallRow.length;
    _wallCt = _wallTotal;
    _delayMs = 20;
    _waitMs = _effectiveDelayMs(_delayMs);
    _elapsed = 0;
    _revealT = -1;
    _revealRoute = null;
  }

  @override
  void update(double dt, Random rnd) {
    if (_maze.isEmpty) return;
    _elapsed += dt;
    _waitMs -= dt * 1000;
    while (_waitMs <= 0) {
      _step(rnd);
      _waitMs += _effectiveDelayMs(_delayMs);
    }
  }

  // 원본 setItems(false): 벽이 줄수록 허무는 간격이 길어진다
  void _step(Random rnd) {
    if (_wallCt > 0) _delayMs = _changeFrequency - _wallCt;
    if (_delayMs < _minFreq) _delayMs = _minFreq;
    // 원본에는 없는 보장: 17초가 지나도 안 이어졌으면 최소 간격으로, 두 굴에 붙은 벽만 허문다
    final hurry = _elapsed > 17 && !isTarget;
    if (hurry) _delayMs = _minFreq;
    _mazeTick(rnd, hurry);
  }

  (int, int) _sides(int r, int c) => r.isOdd
      ? (_maze[r][c - 1], _maze[r][c + 1])
      : (_maze[r - 1][c], _maze[r + 1][c]);

  bool _touches(int idx, int r0, int r1) {
    final (a, b) = _sides(_wallRow[idx], _wallCol[idx]);
    return a == r0 || a == r1 || b == r0 || b == r1;
  }

  void _mazeTick(Random rnd, bool hurry) {
    _wallCt--;
    if (_wallCt <= 1) return;
    final last = _wallCt - 1;
    final r0 = _maze[1][1];
    final r1 = _maze[_rows - 2][_cols - 2];
    int idx;
    if (_wallCt == _wallTotal - 1) {
      idx = 0; // 첫 번째: 시작 칸 바로 아래 벽
    } else if (_wallCt == _wallTotal - 2) {
      idx = _wallTotal - 1; // 두 번째: 끝 칸 바로 옆 벽
    } else if (hurry) {
      final useful = [
        for (var i = 0; i < last; i++)
          if (_touches(i, r0, r1) &&
              _sides(_wallRow[i], _wallCol[i]).$1 !=
                  _sides(_wallRow[i], _wallCol[i]).$2)
            i,
      ];
      idx = useful.isEmpty ? rnd.nextInt(max(1, last)) : pick(rnd, useful);
    } else {
      // 무작위로 고르되, 두 굴에 닿지 않는 벽이면 90% 확률로 다시 고른다
      idx = rnd.nextInt(max(1, last));
      while (!_touches(idx, r0, r1) && rnd.nextDouble() > 0.1) {
        idx = rnd.nextInt(max(1, last));
      }
    }
    _tearDown(_wallRow[idx], _wallCol[idx], r0, r1);
    if (idx < _wallTotal && last < _wallTotal) {
      _wallRow[idx] = _wallRow[last];
      _wallCol[idx] = _wallCol[last];
    }
  }

  /// 벽 양쪽이 다른 굴이면 허물고 하나로 합친다. 시작·끝 굴의 번호는 유지한다.
  void _tearDown(int r, int c, int r0, int r1) {
    final horizontal = r.isOdd;
    final (ar, ac) = horizontal ? (r, c - 1) : (r - 1, c);
    final (br, bc) = horizontal ? (r, c + 1) : (r + 1, c);
    final a = _maze[ar][ac], b = _maze[br][bc];
    if (a == b) return;
    if (a != r0 && a != r1) {
      _fill(ar, ac, a, b);
      _maze[r][c] = b;
    } else {
      _fill(br, bc, b, a);
      _maze[r][c] = a;
    }
  }

  void _fill(int r, int c, int from, int to) {
    final stack = <(int, int)>[(r, c)];
    while (stack.isNotEmpty) {
      final (y, x) = stack.removeLast();
      if (y < 0 || x < 0 || y >= _rows || x >= _cols) continue;
      if (_maze[y][x] != from) continue;
      _maze[y][x] = to;
      stack
        ..add((y + 1, x))
        ..add((y - 1, x))
        ..add((y, x + 1))
        ..add((y, x - 1));
    }
  }

  @override
  void render(Canvas canvas, Size size) {
    if (_maze.isEmpty) return;
    // 원본: 가로(긴 축) 21칸, 세로(짧은 축) 31칸, 칸 9단위
    final cell = min(size.height / 320 * 9,
        min(size.width * 0.96 / _rows, size.height * 0.96 / _cols));
    final u = cell / 9;
    final ox = (size.width - _rows * cell) / 2;
    final oy = (size.height - _cols * cell) / 2;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(ox, oy, _rows * cell, _cols * cell).inflate(3 * u),
            Radius.circular(6 * u)),
        Paint()..color = const Color(0xFF7A4E2D));
    final tunnel = Paint()..color = const Color(0xFF241509);
    final dot = Paint()..color = const Color(0xFF4DA6FF);
    for (var i = 0; i < _rows; i++) {
      final r = _rows - 1 - i; // 원본처럼 가로 방향을 뒤집어 그린다
      for (var c = 0; c < _cols; c++) {
        if (_maze[r][c] == _wall) continue;
        final end = (r == 1 && c == 1) || (r == _rows - 2 && c == _cols - 2);
        if (end) continue;
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(ox + i * cell, oy + c * cell, cell, cell)
                    .inflate(3 * u),
                Radius.circular(6 * u)),
            tunnel);
      }
    }
    // 정답 연출: 시작 칸에서부터 길을 1초 동안 그려 나간다.
    // 굴은 노랑(이어짐) 또는 주황(안 이어짐), 막고 있는 벽은 빨갛게 깜빡인다.
    final route = _revealRoute;
    if (_revealT >= 0 && route != null) {
      final k = (_revealT / _walkSeconds).clamp(0.0, 1.0);
      // 길을 칸 가운데를 잇는 굵은 선으로, 앞에서부터 k만큼만
      final reach = (route.length - 1) * k;
      Offset center((int, int) p) => Offset(
          ox + (_rows - 1 - p.$1 + 0.5) * cell, oy + (p.$2 + 0.5) * cell);
      final line = Path();
      final first = center(route.first);
      line.moveTo(first.dx, first.dy);
      for (var n = 1; n <= reach.ceil() && n < route.length; n++) {
        final p = center(route[n]);
        final q = center(route[n - 1]);
        final f = min(1.0, reach - (n - 1));
        final to = Offset.lerp(q, p, f)!;
        line.lineTo(to.dx, to.dy);
      }
      final ok = isTarget;
      canvas.drawPath(
          line,
          Paint()
            ..color = ok ? const Color(0xFFFFD54F) : const Color(0xFFFF9A3D)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5 * u
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
      final blink = 0.55 + 0.45 * cos(_revealT * 2 * pi * 1.5);
      final blocked = Paint()
        ..color = const Color(0xFFFF4D5E).withValues(alpha: blink);
      for (var n = 0; n <= reach.ceil() && n < route.length; n++) {
        final (r, c) = route[n];
        if (_maze[r][c] != _wall) continue;
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(
                        ox + (_rows - 1 - r) * cell, oy + c * cell, cell, cell)
                    .inflate(1 * u),
                Radius.circular(3 * u)),
            blocked);
      }
    }
    // 파란 점(시작·끝)은 굴 위에 그린다
    for (final (r, c) in [(1, 1), (_rows - 2, _cols - 2)]) {
      final i = _rows - 1 - r;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(ox + i * cell, oy + c * cell, cell, cell)
                  .inflate(3 * u),
              Radius.circular(6 * u)),
          dot);
    }
  }
}
