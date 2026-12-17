import 'dart:math';

import 'package:flutter/material.dart';

import 'minigame.dart';

// 착시·눈대중 계열 미니게임
//
// 좌표는 원본과 같은 단위를 쓴다: 판의 짧은 쪽이 320, `s = size.height / 320`,
// 원본 화면 중심 = size 중심. 원본 draw()의 프레임당 움직임 v는 `v * dt * 30`으로 옮겼다.

const _line = Color(0xFFF4F1FF);
const _accent = Color(0xFF5CC8FF);
const _block = Color(0xFF8C7CF0);

/// 정답이 너무 오래 안 나오면(초) 다음 문제를 정답으로 만든다. (원본에는 없는 보장)
const _forceAfter = 14.0;

double _unit(Size size) => size.height / 320;

/// 원본처럼 선 색이 채널마다 프레임당 1씩 다음 색으로 천천히 바뀐다.
/// 원본은 아무 색이나 골랐지만 여기서는 우리 팔레트 사이를 오간다.
class _ColorDrift {
  double _r = 255, _g = 255, _b = 255;
  Color _to = shapeColors.first;

  void reset(Random rnd) {
    final from = pick(rnd, shapeColors);
    _r = from.r * 255;
    _g = from.g * 255;
    _b = from.b * 255;
    _pickTarget(rnd);
  }

  void _pickTarget(Random rnd) {
    final options = shapeColors.where((c) => c != _to).toList();
    _to = pick(rnd, options);
  }

  static double _toward(double v, double target, double step) =>
      v < target ? min(v + step, target) : max(v - step, target);

  void step(double dt, Random rnd) {
    final d = 30 * dt;
    _r = _toward(_r, _to.r * 255, d);
    _g = _toward(_g, _to.g * 255, d);
    _b = _toward(_b, _to.b * 255, d);
    if (_r == _to.r * 255 && _g == _to.g * 255 && _b == _to.b * 255) {
      _pickTarget(rnd);
    }
  }

  Color get color =>
      Color.fromARGB(255, _r.round(), _g.round(), _b.round());
}

/// 판정 뒤 정답 연출 시계. 엔진이 판정 화면에서 [reveal]로 흐른 시간을 넣어 준다.
/// 원본처럼 누군가 누른 뒤 그림을 움직여 두 길이·양을 맞대어 보여 준다.
mixin _RevealClock on MiniGame {
  double _rt = 0;

  /// 판정 뒤 흐른 원본 프레임 수(30fps). 진행 중이면 0.
  double get revealFrames => _rt * 30;

  void resetReveal() => _rt = 0;

  @override
  void reveal(double t) => _rt = t;
}

/// 맞대어 본 두 길이의 끝을 이어 주는 기준선 (점선)
void _guide(Canvas canvas, Offset a, Offset b, double s, double alpha) {
  if (alpha <= 0) return;
  final paint = Paint()
    ..color = const Color(0xFFFFD54F).withValues(alpha: alpha)
    ..strokeWidth = 2.5 * s;
  final d = b - a;
  final len = d.distance;
  if (len <= 0) return;
  final u = d / len;
  const dash = 6.0, gap = 4.0;
  for (var t = 0.0; t < len; t += (dash + gap) * s) {
    final e = min(len, t + dash * s);
    canvas.drawLine(a + u * t, a + u * e, paint);
  }
}

/// 두 길이로 정답 글자 만들기
String _lengthAnswer(String what, int a, int b) =>
    a == b ? '$what 길이 같음 ($a : $b)' : '$what 길이 다름 ($a : $b)';

// ───────────────────────── 물 높이 ─────────────────────────

/// 사다리꼴 칸 하나 (원본 WaterLevel.Canister). 단위는 원본 픽셀.
class _Vessel {
  _Vessel(this.height, this.bottom, this.top);

  final int height;
  final int bottom; // 아래쪽 폭
  final int top; // 위쪽 폭
  double fill = 0; // 채워진 높이

  double get volume => 0.5 * height * (top + bottom);

  /// 넓이 [v]만큼 물을 채웠을 때의 높이. 폭이 아래→위로 고르게 변한다.
  double heightFor(double v) {
    if (top == bottom) return height * v / volume;
    final k = (top - bottom) / height; // 높이당 폭 변화
    final disc = bottom * bottom + 2 * k * v;
    return (-bottom + sqrt(max(0, disc))) / k;
  }

  /// 채우고 남은 양을 돌려준다.
  double fillWith(double v) {
    if (v >= volume) {
      fill = height.toDouble();
      return v - volume;
    }
    fill = heightFor(v).clamp(0, height.toDouble());
    return 0;
  }
}

class WaterLevelGame extends TimedMiniGame with _RevealClock {
  static const _maxVessels = 5;
  static const _minHeight = 20, _maxHeight = 50;
  static const _baseWidth = 50;

  final _left = <_Vessel>[];
  final _right = <_Vessel>[];
  int _delayMs = 1000;
  double _minRatio = 0.1;
  double _dry = 0;
  double _amtL = 0, _amtR = 0; // 양쪽에 부은 물 (넓이)

  @override
  double get revealSeconds => 1.4;

  @override
  String? get answerText {
    if (_amtL == _amtR) return '양쪽 물의 양 같음';
    final big = max(_amtL, _amtR), small = min(_amtL, _amtR);
    final pct = ((big - small) / small * 100).round();
    return '물의 양 다름 (한쪽이 $pct% 많음)';
  }

  @override
  String get title => '물의 양';
  @override
  String get hint => '양쪽 물의 양이 같을 때!';

  @override
  void init(Random rnd) {
    // 원본은 난이도 분기가 비어 있고(1초, 최소 차이 넓이 50) 게임 목록에도 빠진 미완성 모드다.
    // 그대로는 눈으로 가릴 수 없는 차이라 난이도별 시간·최소 차이를 정했다.
    switch (difficulty) {
      case 0:
        _delayMs = 2000;
        _minRatio = 0.3;
      case 1:
        _delayMs = 1600;
        _minRatio = 0.22;
      case 2:
        _delayMs = 1300;
        _minRatio = 0.15;
      default:
        _delayMs = 1000;
        _minRatio = 0.1;
    }
  }

  List<_Vessel> _stack(Random rnd) {
    final n = rnd.nextInt(_maxVessels) + 1;
    final out = <_Vessel>[];
    _Vessel? below;
    for (var i = 0; i < n; i++) {
      final h = rnd.nextInt(_maxHeight - _minHeight) + _minHeight;
      var top = rnd.nextInt(20) + 20;
      if (rnd.nextInt(3) == 2 && below != null) top = below.top;
      final v = _Vessel(h, below?.top ?? _baseWidth, top);
      out.add(v);
      below = v;
    }
    return out;
  }

  static double _capacity(List<_Vessel> s) =>
      s.fold(0.0, (a, v) => a + v.volume);

  static void _pour(List<_Vessel> s, double amount) {
    var left = amount;
    for (final v in s) {
      left = v.fillWith(left);
    }
  }

  /// 원본 setItems. 3번에 1번 양쪽 물의 양이 같다.
  bool _setItems(Random rnd, {required bool first}) {
    var same = rnd.nextInt(3) == 2;
    if (first) same = false;
    if (!first && _dry >= _forceAfter) same = true;

    _left
      ..clear()
      ..addAll(_stack(rnd));
    _right
      ..clear()
      ..addAll(_stack(rnd));

    final cap = min(_capacity(_left), _capacity(_right));
    double amount() => rnd.nextInt(max(1, (0.8 * cap).floor())) + 0.2 * cap;
    final l = amount();
    var r = l;
    if (!same) {
      final minDist = max(50.0, l * _minRatio);
      r = amount();
      for (var i = 0; i < 200 && (r - l).abs() < minDist; i++) {
        r = amount();
      }
      if ((r - l).abs() < minDist) {
        r = l + minDist <= cap ? l + minDist : l - minDist;
      }
    }
    _pour(_left, l);
    _pour(_right, r);
    _amtL = l;
    _amtR = r;
    return same;
  }

  @override
  void startRound(Random rnd) {
    _dry = 0;
    target = _setItems(rnd, first: true);
    timer(_delayMs, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    target = _setItems(rnd, first: false);
    if (target) _dry = 0;
    timer(_delayMs, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _dry += dt;
  }

  void _drawStack(Canvas canvas, List<_Vessel> stack, double cx, double baseY,
      double s, {double fade = 1}) {
    final body = Paint()..color = _line.withValues(alpha: 0.14 * fade);
    final edge = Paint()
      ..color = _line.withValues(alpha: 0.55 * fade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * s
      ..strokeJoin = StrokeJoin.round;
    final water = Paint()..color = _accent.withValues(alpha: 0.9 * fade);

    var y = baseY;
    for (final v in stack) {
      final hb = v.bottom / 2 * s, ht = v.top / 2 * s, h = v.height * s;
      final shape = Path()
        ..moveTo(cx - hb, y)
        ..lineTo(cx + hb, y)
        ..lineTo(cx + ht, y - h)
        ..lineTo(cx - ht, y - h)
        ..close();
      canvas.drawPath(shape, body);
      if (v.fill > 0) {
        final f = v.fill / v.height;
        final hf = (v.bottom + (v.top - v.bottom) * f) / 2 * s;
        final fy = y - v.fill * s;
        canvas.drawPath(
          Path()
            ..moveTo(cx - hb, y)
            ..lineTo(cx + hb, y)
            ..lineTo(cx + hf, fy)
            ..lineTo(cx - hf, fy)
            ..close(),
          water,
        );
      }
      canvas.drawPath(shape, edge);
      y -= h;
    }
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = _unit(size);
    final c = size.center(Offset.zero);
    final baseY = c.dy + 120 * s;
    final rf = revealFrames;
    if (rf <= 0) {
      _drawStack(canvas, _left, c.dx - 60 * s, baseY, s);
      _drawStack(canvas, _right, c.dx + 60 * s, baseY, s);
      return;
    }
    // 판정 뒤: 그릇을 흐리게 하고, 양쪽 물을 똑같은 곧은 통에 옮겨 부어 높이를 맞대 본다
    final p = min(1.0, rf / 30);
    _drawStack(canvas, _left, c.dx - 60 * s, baseY, s, fade: 1 - 0.85 * p);
    _drawStack(canvas, _right, c.dx + 60 * s, baseY, s, fade: 1 - 0.85 * p);
    const tubeW = 44.0, tubeH = 220.0;
    final k = tubeH * 0.9 / max(1.0, max(_amtL, _amtR));
    final fill = min(1.0, rf / 36);
    double levelOf(double amt) => baseY - amt * k * fill * s;
    for (final (cx, amt) in [(c.dx - 60 * s, _amtL), (c.dx + 60 * s, _amtR)]) {
      final tube = Rect.fromLTRB(
          cx - tubeW / 2 * s, baseY - tubeH * s, cx + tubeW / 2 * s, baseY);
      canvas.drawRect(tube, Paint()..color = _line.withValues(alpha: 0.12 * p));
      canvas.drawRect(Rect.fromLTRB(tube.left, levelOf(amt), tube.right, baseY),
          Paint()..color = _accent.withValues(alpha: p));
      canvas.drawRect(
          tube,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * s
            ..color = _line.withValues(alpha: 0.8 * p));
    }
    // 다 부으면 한쪽 높이에 기준선
    final g = ((rf - 36) / 6).clamp(0.0, 1.0);
    final ly = levelOf(_amtL);
    _guide(canvas, Offset(c.dx - 90 * s, ly), Offset(c.dx + 90 * s, ly), s, g);
  }
}

// ───────────────────────── 막대 길이 (T 착시) ─────────────────────────

class TIllusionGame extends TimedMiniGame with _RevealClock {
  int _delayMs = 2000, _steps = 4, _minDiff = 20;
  int _l1 = 100, _l2 = 100; // 가로 막대, 세로 막대 (원본 단위)
  double _angle = 10; // 도. 프레임당 1도씩 계속 돈다.
  double _dry = 0;
  final _color = _ColorDrift();

  @override
  double get revealSeconds => 1.6;

  @override
  String? get answerText => _l1 == _l2
      ? '가로·세로 길이 같음 ($_l1 : $_l2)'
      : '가로·세로 길이 다름 ($_l1 : $_l2)';

  @override
  String get title => '막대 길이';
  @override
  String get hint => '가로·세로 막대 길이가 같을 때!';

  @override
  void init(Random rnd) {
    switch (difficulty) {
      case 0:
        _delayMs = 3000;
        _steps = 3;
        _minDiff = 30;
      case 1:
        _delayMs = 2000;
        _steps = 4;
        _minDiff = 20;
      case 2:
        _delayMs = 1400;
        _steps = 6;
        _minDiff = 15;
      default:
        _delayMs = 1000;
        _steps = 8;
        _minDiff = 10;
    }
    _color.reset(rnd);
  }

  int _len(Random rnd) => rnd.nextInt(_steps) * _minDiff + 60;

  /// 원본 setItems. 첫 문제는 항상 다르고, 이후엔 4번에 1번(+우연히 같은 경우) 같다.
  bool _setItems(Random rnd, {required bool first}) {
    _l1 = _len(rnd);
    _l2 = _len(rnd);
    if (first) {
      while (_l1 == _l2) {
        _l2 = _len(rnd);
      }
      _color.reset(rnd);
    } else if (rnd.nextInt(4) == 1 || _dry >= _forceAfter) {
      _l2 = _l1;
    }
    return _l1 == _l2;
  }

  @override
  void startRound(Random rnd) {
    _dry = 0;
    resetReveal();
    target = _setItems(rnd, first: true);
    timer(_delayMs, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    target = _setItems(rnd, first: false);
    if (target) _dry = 0;
    timer(_delayMs, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _dry += dt;
    _angle = (_angle + 30 * dt) % 360;
    _color.step(dt, rnd);
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = _unit(size);
    final rf = revealFrames;
    final paint = Paint()
      ..color = _color.color
      ..strokeWidth = 20 * s
      ..strokeCap = StrokeCap.butt;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate((_angle + rf) * pi / 180);
    canvas.drawLine(
        Offset(-_l1 / 2 * s, -30 * s), Offset(_l1 / 2 * s, -30 * s), paint);

    // 판정 뒤: 세로 막대를 90도 눕혀 가로 막대 옆에 대 본다
    var shift = 0.0;
    if (rf > 0) {
      final a = min(90.0, 2 * rf);
      canvas.rotate(a * pi / 180);
      shift = a * (_l1 / 2 - 18) / 90;
    }
    canvas.drawLine(Offset(0, (-18 - shift) * s),
        Offset(0, (-18 + _l2 - shift) * s), paint);
    if (rf > 0) {
      // 다 눕히면 가로 막대 양 끝에 기준선 (세로 막대는 가로 막대 오른쪽 끝에 맞춰져 있다)
      final g = ((rf - 45) / 6).clamp(0.0, 1.0);
      canvas.rotate(-pi / 2);
      for (final x in [-_l1 / 2, _l1 / 2]) {
        _guide(canvas, Offset(x * s, -48 * s), Offset(x * s, 18 * s), s, g);
      }
    }
    canvas.restore();
  }
}

// ───────────────────────── 화살표 길이 (뮐러-라이어) ─────────────────────────

class ArrowIllusionGame extends TimedMiniGame with _RevealClock {
  int _delayMs = 2500, _steps = 4, _minDiff = 20;
  int _l1 = 100, _l2 = 100; // 날개가 바깥(길어 보임) / 화살촉(짧아 보임)
  double _fin = 0.9; // 날개 각도(라디안)
  bool _firstGo = true;
  double _dry = 0;

  @override
  double get revealSeconds => _l1 / 90 + 0.4;

  @override
  String? get answerText => _lengthAnswer('두 선', _l1, _l2);

  @override
  String get title => '화살표 길이';
  @override
  String get hint => '두 선 길이가 같을 때!';

  @override
  void init(Random rnd) {
    switch (difficulty) {
      case 0:
        _delayMs = 3000;
        _steps = 3;
        _minDiff = 30;
      case 1:
        _delayMs = 2500;
        _steps = 4;
        _minDiff = 20;
      case 2:
        _delayMs = 1600;
        _steps = 6;
        _minDiff = 15;
      default:
        _delayMs = 1200;
        _steps = 8;
        _minDiff = 10;
    }
  }

  /// 원본 setItems. 이후 문제는 5번에 1번(+우연히 같은 경우) 같다.
  bool _setItems(Random rnd, {required bool first}) {
    _l1 = rnd.nextInt(_steps) * _minDiff + 60;
    _l2 = rnd.nextInt(_steps) * _minDiff + 60;
    if (first) {
      while (_l1 == _l2) {
        _l2 = rnd.nextInt(_steps) * _minDiff + 40;
      }
    } else if (rnd.nextInt(5) == 1 || _dry >= _forceAfter) {
      _l2 = _l1;
    }
    _firstGo = first;
    // 날개 각도: 2π/5 ~ 2π/9 사이
    _fin = pi / ((rnd.nextInt(40) / 10 + 5) / 2);
    return _l1 == _l2;
  }

  @override
  void startRound(Random rnd) {
    _dry = 0;
    resetReveal();
    target = _setItems(rnd, first: true);
    timer(_delayMs, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    target = _setItems(rnd, first: false);
    if (target) _dry = 0;
    timer(_delayMs, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _dry += dt;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = _unit(size);
    final rf = revealFrames;
    final comparing = rf > 0;
    final cx = size.width / 2;
    final fin = 40 * s;
    final l1 = _l1 * s, l2 = _l2 * s;
    // 두 선이 한 줄로 이어진다: 아래 끝 y0, 이음매 ym, 위 끝 yt
    final y0 = size.height / 2 + (fin + l1 + l2) / 2 - fin;
    final ym = y0 - l1, yt = ym - l2;
    final dx = sin(_fin) * fin, dy = cos(_fin) * fin;

    final wing = Paint()
      ..color = comparing ? _line.withValues(alpha: 0.35) : _line
      ..strokeWidth = 10 * s
      ..strokeCap = StrokeCap.round;
    // 아래 끝: 바깥으로 벌어진 날개
    canvas.drawLine(Offset(cx - dx, y0 + dy), Offset(cx, y0), wing);
    canvas.drawLine(Offset(cx + dx, y0 + dy), Offset(cx, y0), wing);
    // 이음매: 위로 벌어진 날개 (아래 선엔 바깥 날개, 위 선엔 화살촉)
    canvas.drawLine(Offset(cx - dx, ym - dy), Offset(cx, ym), wing);
    canvas.drawLine(Offset(cx + dx, ym - dy), Offset(cx, ym), wing);
    // 위 끝: 화살촉
    canvas.drawLine(Offset(cx - dx, yt + dy), Offset(cx, yt), wing);
    canvas.drawLine(Offset(cx + dx, yt + dy), Offset(cx, yt), wing);

    final shaft = Paint()
      ..strokeWidth = 10 * s
      ..strokeCap = StrokeCap.butt
      ..color = _firstGo ? shapeColors[0] : _line;
    canvas.drawLine(Offset(cx, y0), Offset(cx, ym), shaft);

    // 판정 뒤: 위 선을 옆으로 비켜 아래 선 옆으로 내려 길이를 맞대 본다
    final offX = comparing ? min(15.0, rf) : 0.0;
    final offY = comparing ? min(_l1.toDouble(), 3 * rf) : 0.0;
    shaft.color = _firstGo ? shapeColors[3] : _line;
    final x2 = cx + offX * s;
    canvas.drawLine(
        Offset(x2, ym + offY * s), Offset(x2, yt + offY * s), shaft);
    if (comparing) {
      // 다 내려오면 아래 선 양 끝에 기준선
      final g = ((rf - _l1 / 3) / 6).clamp(0.0, 1.0);
      for (final y in [y0, ym]) {
        _guide(canvas, Offset(cx - 28 * s, y), Offset(cx + 42 * s, y), s, g);
      }
    }
  }
}

// ───────────────────────── 트랙 크기 (폰조 착시) ─────────────────────────

class TracksIllusionGame extends TimedMiniGame with _RevealClock {
  int _delayMs = 2000, _steps = 4, _minDiff = 20;
  int _l1 = 100, _l2 = 100; // 좁은 쪽 막대, 넓은 쪽 막대 (원본 단위)
  double _angle = 10; // 도. 프레임당 0.1도씩 돈다.
  double _dry = 0;
  final _color = _ColorDrift();

  @override
  double get revealSeconds => 1.6;

  @override
  String? get answerText => _lengthAnswer('두 막대', _l1, _l2);

  @override
  String get title => '트랙 크기';
  @override
  String get hint => '철로 위 두 막대 길이가 같을 때!';

  @override
  void init(Random rnd) {
    switch (difficulty) {
      case 0:
        _delayMs = 3000;
        _steps = 3;
        _minDiff = 30;
      case 1:
        _delayMs = 2000;
        _steps = 4;
        _minDiff = 20;
      case 2:
        _delayMs = 1400;
        _steps = 6;
        _minDiff = 15;
      default:
        _delayMs = 1000;
        _steps = 8;
        _minDiff = 10;
    }
    _color.reset(rnd);
  }

  /// 원본 setItems. 첫 문제는 항상 다르고, 이후엔 4번에 1번(+우연히 같은 경우) 같다.
  bool _setItems(Random rnd, {required bool first}) {
    _l1 = rnd.nextInt(_steps) * _minDiff + 50;
    _l2 = rnd.nextInt(_steps) * _minDiff + 50;
    if (first) {
      while (_l1 == _l2) {
        _l2 = rnd.nextInt(_steps) * _minDiff + 60;
      }
      _color.reset(rnd);
    } else if (rnd.nextInt(4) == 1 || _dry >= _forceAfter) {
      _l2 = _l1;
    }
    return _l1 == _l2;
  }

  @override
  void startRound(Random rnd) {
    _dry = 0;
    resetReveal();
    target = _setItems(rnd, first: true);
    timer(_delayMs, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    target = _setItems(rnd, first: false);
    if (target) _dry = 0;
    timer(_delayMs, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _dry += dt;
    _angle = (_angle + 3 * dt) % 360;
    _color.step(dt, rnd);
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = _unit(size);
    final rf = revealFrames;
    final comparing = rf > 0;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate((_angle + rf * 0.1) * pi / 180);

    // 왼쪽으로 좁아지는 두 레일
    final rail = Paint()
      ..color = comparing ? _line.withValues(alpha: 0.27) : _line
      ..strokeWidth = 5 * s
      ..strokeCap = StrokeCap.butt;
    canvas.drawLine(Offset(-85 * s, -10 * s), Offset(85 * s, -75 * s), rail);
    canvas.drawLine(Offset(-85 * s, 10 * s), Offset(85 * s, 75 * s), rail);

    // 침목 15개: 넓은 쪽으로 갈수록 길고 두껍고 간격이 벌어진다
    var u = -85.0;
    for (var i = 0; i < 15; i++) {
      final gap = 20 + (u + 85) / 170 * 130; // 그 자리의 레일 간격
      rail.strokeWidth = gap / 10 * s;
      final half = gap * 1.3 / 2 * s;
      canvas.drawLine(Offset(u * s, -half), Offset(u * s, half), rail);
      u += gap * gap / 220;
    }

    // 좁은 쪽 막대(가늘게)와 넓은 쪽 막대(굵게)
    final bar = Paint()
      ..color = _color.color
      ..strokeCap = StrokeCap.butt;
    bar.strokeWidth = 6 * s;
    final x1 = -60 * s;
    canvas.drawLine(Offset(x1, -_l1 / 2 * s), Offset(x1, _l1 / 2 * s), bar);
    // 판정 뒤: 넓은 쪽 막대를 좁은 쪽 막대 옆으로 끌어와 맞대 본다
    final comp = comparing ? min(80.0, 2 * rf) : 0.0;
    bar.strokeWidth = 15 * s;
    final x2 = (40 - comp) * s;
    canvas.drawLine(Offset(x2, -_l2 / 2 * s), Offset(x2, _l2 / 2 * s), bar);
    if (comparing) {
      // 다 끌어오면 가는 막대 양 끝에 기준선
      final g = ((rf - 40) / 6).clamp(0.0, 1.0);
      for (final y in [-_l1 / 2, _l1 / 2]) {
        _guide(canvas, Offset(-78 * s, y * s), Offset(-22 * s, y * s), s, g);
      }
    }
    canvas.restore();
  }
}

// ───────────────────────── 공이 들어갈까 ─────────────────────────

class BallFitsGame extends TimedMiniGame with _RevealClock {
  static const _bMin = 20, _bMax = 200, _bxMax = 100;

  int _step = 20, _maxSpeed = 30;
  bool _allowTight = false;

  // 원본 단위. 공은 반지름 _bSize, 가로 위치 _bx(중심 기준), 높이 _by(위 가장자리부터).
  // 구멍은 _hx ~ _hx + _hSize (중심 기준).
  int _bSize = 40, _hSize = 60, _bx = 0, _hx = -30, _speed = 30;
  double _by = 0;
  bool _correct = false;
  Color _ballColor = shapeColors[2];
  double _dry = 0;

  @override
  double get revealSeconds => 1.4;

  @override
  String? get answerText => _correct ? '공이 구멍을 통과함' : '공이 구멍에 걸림';

  @override
  String get title => '공이 들어갈까';
  @override
  String get hint => '떨어지는 공이 구멍을 통과할 수 있을 때!';

  @override
  void init(Random rnd) {
    switch (difficulty) {
      case 0:
        _step = 20;
        _maxSpeed = 30;
        _allowTight = false;
      case 1:
        _step = 10;
        _maxSpeed = 50;
        _allowTight = false;
      case 2:
        _step = 5;
        _maxSpeed = 80;
        _allowTight = true;
      default:
        _step = 5;
        _maxSpeed = 100;
        _allowTight = true;
    }
  }

  bool _acceptable(bool want) {
    final fits = _hx <= _bx - _bSize && _hx + _hSize >= _bx + _bSize;
    final tight = _hx == _bx - _bSize || _hx + _hSize == _bx + _bSize;
    final slack = (_bx - _bSize - _hx).abs() + (_bx + _bSize - _hx - _hSize).abs();
    if (fits != want) return false;
    if (_bSize < _bMin || _bSize > _bMax) return false;
    if (_hSize < _bMin || _hSize * 2 > _bMax) return false;
    if (_bx.abs() + _bSize > _bxMax) return false;
    if (_hx + _hSize > _bxMax || _hx < -_bMax) return false;
    if (slack > 100) return false; // 아슬아슬한 것만
    if (fits && tight && !_allowTight) return false;
    return true;
  }

  /// 원본 setItems(새 공). 6번에 1번 공이 구멍에 들어간다.
  void _newBall(Random rnd, {required bool first}) {
    _correct = rnd.nextInt(30) < 5;
    if (!first && _dry >= _forceAfter - 3) _correct = true;
    if (first) _correct = false;
    _ballColor = pick(rnd, shapeColors);
    _by = 0;

    var found = false;
    for (var i = 0; i < 100000 && !found; i++) {
      _bSize = rnd.nextInt((_bMax - _bMin) ~/ _step) * _step + _bMin;
      _hSize = rnd.nextInt((_bMax - _bMin) * 2 ~/ _step) * _step + _bMin;
      _bx = rnd.nextInt(_bxMax * 2 ~/ _step) * _step - _bxMax;
      _hx = rnd.nextInt(_bxMax * 2 ~/ _step) * _step - _bxMax;
      found = _acceptable(_correct);
    }
    if (!found) {
      // 거의 일어나지 않지만 무한 반복 대신 정해진 배치로
      _bx = 0;
      _hx = -40;
      _hSize = 80;
      _bSize = _correct ? 30 : 50;
    }
    _speed = rnd.nextInt(_maxSpeed - 5) + 20 + rnd.nextInt(10);
    target = _correct;
    if (_correct) _dry = 0;
  }

  @override
  void startRound(Random rnd) {
    _dry = 0;
    _newBall(rnd, first: true);
  }

  // 원본은 0.1초마다 공이 다 떨어졌는지 확인했다. 여기서는 tick에서 바로 본다.
  @override
  void onTimer(Random rnd) {}

  @override
  void tick(double dt, Random rnd) {
    _dry += dt;
    _by += _speed / 10 * dt * 30;
    if (_by > _bSize + 340) _newBall(rnd, first: false);
  }

  /// 판정 뒤 공의 높이: 걸리면 바닥판 위에 얹히고, 통과하면 끝까지 떨어진다.
  double _revealY(Size size) {
    final rf = revealFrames;
    if (rf <= 0) return _by;
    final floorTop = size.height / _unit(size) - 40;
    final rest = floorTop - _bSize;
    final p = min(1.0, rf / 30);
    if (_correct) {
      final end = floorTop + 40 + _bSize;
      return _by + (max(_by, end) - _by) * p;
    }
    final from = min(_by, rest);
    return from + (rest - from) * p;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = _unit(size);
    final cx = size.width / 2;
    final by = _revealY(size);
    canvas.drawCircle(
        Offset(cx + _bx * s, by * s), _bSize * s, Paint()..color = _ballColor);

    // 공은 바닥판 뒤로 지나간다 (원본 그리기 순서)
    final floor = Paint()..color = _block;
    final top = size.height - 40 * s, bottom = size.height - 10 * s;
    final leftEnd = cx + _hx * s;
    final rightStart = cx + (_hx + _hSize) * s;
    if (leftEnd > 10 * s) {
      canvas.drawRect(Rect.fromLTRB(10 * s, top, leftEnd, bottom), floor);
    }
    if (rightStart < size.width - 10 * s) {
      canvas.drawRect(
          Rect.fromLTRB(rightStart, top, size.width - 10 * s, bottom), floor);
    }
    // 판정 뒤: 공 양 끝에서 바닥까지 기준선을 내려 구멍과 견줘 본다
    final g = (revealFrames / 10).clamp(0.0, 1.0);
    if (g > 0) {
      for (final x in [_bx - _bSize, _bx + _bSize]) {
        _guide(canvas, Offset(cx + x * s, 10 * s), Offset(cx + x * s, bottom),
            s, g);
      }
    }
  }
}
