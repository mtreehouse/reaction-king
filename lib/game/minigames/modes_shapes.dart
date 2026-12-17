import 'dart:math';

import 'package:flutter/painting.dart';

import '../../theme.dart';
import 'minigame.dart';

// 도형·기호·보드 계열 미니게임.
// 좌표는 원본과 같은 논리 단위(판 높이 = 320)로 계산하고 그릴 때 s(= size.height / 320)를 곱한다.

typedef _Combo = (ShapeType, int); // (모양, 색 번호)

/// 원본에서 몇 초 동안 정답이 안 나올 수 있는 모드는 이 시간이 지나면 정답을 만들어 준다.
const _forceAfter = 11.5;

/// 칸·우물 배경 (원본 darkish / darkdarkish 자리)
const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);
const _slotColor = Color(0xFF2B2459);
const _wellColor = Color(0xFF0C0920);
const _purple = Color(0xFFC08CFF);
const _orange = Color(0xFFFF9F43);

/// 한 칸짜리 아이콘 종류 (ThreeItems·FiveDifferent 공용)
const _icons = <(ShapeType, Color)>[
  (ShapeType.circle, Color(0xFFFF5C8A)),
  (ShapeType.square, Color(0xFF5CC8FF)),
  (ShapeType.triangle, Color(0xFFFFD25C)),
  (ShapeType.star, Color(0xFF8CFF7A)),
  (ShapeType.diamond, _purple),
  (ShapeType.hexagon, _orange),
];

/// 정답 글자에 쓰는 [_icons]의 모양 기호 (ThreeItems는 앞 5종만 쓴다)
const _iconGlyphs = ['●', '■', '▲', '★', '◆', '⬢'];

void _drawTurned(Canvas canvas, ShapeType type, Offset c, double r, Color color,
    double angle) {
  if (angle == 0) {
    drawShape(canvas, type, c, r, color);
    return;
  }
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(angle);
  drawShape(canvas, type, Offset.zero, r, color);
  canvas.restore();
}

/// 원본 ThreeItems·FiveDifferent·Dice의 가운데 2열 × 3칸 배치.
/// 0~2번은 왼쪽(논리 x가 작은 쪽) 열 위→아래, 3~5번은 오른쪽 열. 칸의 왼쪽 위 좌표와 한 변.
(List<Offset>, double) _slotLayout(Size size) {
  final s = size.height / 320;
  final side = min((size.width - 18 * s) / 2, (size.height - 104 * s) / 3);
  final gap = 6 * s;
  final cx = size.width / 2;
  final top = size.height / 2 - (3 * side + 2 * gap) / 2;
  return (
    [
      for (var i = 0; i < 3; i++) Offset(cx - 3 * s - side, top + i * (side + gap)),
      for (var i = 0; i < 3; i++) Offset(cx + 3 * s, top + i * (side + gap)),
    ],
    side,
  );
}

void _drawSlot(Canvas canvas, Offset topLeft, double side, double s) {
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        topLeft & Size(side, side), Radius.circular(5 * s)),
    Paint()..color = _slotColor,
  );
}

// ───────────────────────── 판정 뒤 정답 보여 주기 ─────────────────────────

/// 판정 뒤 정답 연출에 흐른 시간을 기억한다. 연출 중이 아니면 -1.
/// 연출 중에는 update가 불리지 않으므로 판은 누른 순간의 모습 그대로 멈춰 있다.
/// 각 모드의 startRound에서 [_revealT]를 -1로 되돌린다.
mixin _RevealClock on MiniGame {
  double _revealT = -1;

  @override
  void reveal(double t) => _revealT = t;

  /// 연출 시작 [start]초 뒤부터 [dur]초 동안 0→1로 부드럽게 오르는 진행도.
  /// 연출 중이 아니면 0.
  double _revealK([double dur = 0.5, double start = 0]) {
    if (_revealT < 0) return 0;
    final x = ((_revealT - start) / dur).clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }
}

/// 정답 항목을 두르는 흰 고리. [k]는 0~1 진행도(투명도).
void _drawRing(Canvas canvas, Offset c, double r, double k, double s) {
  if (k <= 0) return;
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..color = _white.withValues(alpha: k)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * s,
  );
}

/// 정답이 아닌 항목을 흐리게 할 때의 불투명도 배율
double _dimmed(double k) => 1 - 0.75 * k;

// ───────────────────────── 같은 모양 2개 (Pairs) ─────────────────────────

class _Lane {
  List<int> kind = [];
  List<double> angle = []; // 도
  List<int> spin = []; // 프레임마다 spin/10 도
  double y = 0;
  double speed = 0;
}

/// 원본 Pairs: 가운데 두 줄(가운데 ±50)에 아이콘 4개씩이 서로 반대 방향으로 흘러가며 돈다.
/// 새 아이콘은 1/6 확률(마지막 허용 뒤 7~20초 사이엔 1/2)로만 짝을 만들 수 있다.
/// 화면에 보이는 아이콘 중 같은 것이 2개 있으면 정답.
class PairShapesGame extends MiniGame with _RevealClock {
  static const _iconSize = 64.0, _iconGap = 20.0, _laneOffset = 50.0;
  static const _step = _iconSize + _iconGap;
  static const _perLane = 320 ~/ (64 + 20) + 1; // 4
  static final List<_Combo> _kinds = [
    for (final t in ShapeType.values)
      for (var c = 0; c < 3; c++) (t, c),
  ]; // 원본 아이콘 18종

  final _lanes = [_Lane(), _Lane()]; // 0: +y로 흐름(원본 upper), 1: −y로 흐름(lower)
  int _maxLaneSpeed = 10;
  double _clock = 0, _lastAllow = 0, _quiet = 0;
  bool _target = false;

  @override
  String get title => '같은 모양 2개';
  @override
  String get hint => '모양·색이 똑같은 2개가 있을 때!';
  @override
  bool get isTarget => _target;
  @override
  double get revealSeconds => 0.6;

  @override
  void init(Random rnd) {
    _maxLaneSpeed = const [10, 20, 60, 70][difficulty.clamp(0, 3)];
  }

  @override
  void startRound(Random rnd) {
    _revealT = -1;
    // 원본은 짝이 없을 때까지 다시 뽑는다. 서로 다른 8개를 고르는 것과 같다.
    final kinds = List.generate(_kinds.length, (i) => i)..shuffle(rnd);
    for (var l = 0; l < 2; l++) {
      final lane = _lanes[l];
      lane.kind = [for (var i = 0; i < _perLane; i++) kinds[l * _perLane + i]];
      lane.angle = [for (var i = 0; i < _perLane; i++) rnd.nextInt(360).toDouble()];
      lane.spin = [for (var i = 0; i < _perLane; i++) rnd.nextInt(11) - 5];
    }
    _lanes[0]
      ..y = -_step
      ..speed = (rnd.nextInt(_maxLaneSpeed - 5) + 10).toDouble();
    _lanes[1]
      ..y = 0
      ..speed = -(rnd.nextInt(_maxLaneSpeed - 5) + 10).toDouble();
    _target = false;
    _quiet = 0;
  }

  /// 아이콘 중심(논리 y)에 따른 불투명도. 판 가장자리 40 단위에서 서서히 나타나고 사라진다.
  static double _alpha(double c) {
    if (c <= -10 || c >= 330) return 0;
    if (c < 30) return (10 + c) / 40;
    if (c > 290) return (330 - c) / 40;
    return 1;
  }

  double _center(_Lane lane, int i) => lane.y + i * _step + _iconSize / 2;

  /// 같은 아이콘 쌍의 수. [visibleOnly]면 눈에 보이는 아이콘만 센다.
  int _pairs({required bool visibleOnly}) {
    final seen = <int, int>{};
    var pairs = 0;
    for (final lane in _lanes) {
      for (var i = 0; i < lane.kind.length; i++) {
        final k = lane.kind[i];
        if (k < 0) continue;
        if (visibleOnly && _alpha(_center(lane, i)) < 0.35) continue;
        final n = seen[k] ?? 0;
        pairs += n;
        seen[k] = n + 1;
      }
    }
    return pairs;
  }

  /// 눈에 보이는 아이콘 중 2개 이상 있는 종류 (정답 연출용)
  Set<int> _pairKinds() {
    final seen = <int, int>{};
    for (final lane in _lanes) {
      for (var i = 0; i < lane.kind.length; i++) {
        final k = lane.kind[i];
        if (k < 0 || _alpha(_center(lane, i)) < 0.35) continue;
        seen[k] = (seen[k] ?? 0) + 1;
      }
    }
    return {
      for (final e in seen.entries)
        if (e.value >= 2) e.key,
    };
  }

  void _newItem(Random rnd, _Lane lane, int idx) {
    var allow = rnd.nextInt(6) == 1;
    final since = _clock - _lastAllow;
    if (since > 7 && since < 20) allow = rnd.nextInt(2) == 1;
    lane.angle[idx] = rnd.nextInt(360).toDouble();
    lane.spin[idx] = rnd.nextInt(11) - 5;
    lane.kind[idx] = -1;
    if (_quiet >= _forceAfter) {
      // 보장: 같은 줄에서 한동안 화면에 남을 아이콘(1·2번)과 똑같이 만든다
      lane.kind[idx] = lane.kind[1 + rnd.nextInt(2)];
      _lastAllow = _clock;
      return;
    }
    final before = _pairs(visibleOnly: false);
    lane.kind[idx] = rnd.nextInt(_kinds.length);
    if (allow) {
      _lastAllow = _clock;
      return;
    }
    for (var tries = 0;
        tries < 200 && _pairs(visibleOnly: false) > before;
        tries++) {
      lane.kind[idx] = rnd.nextInt(_kinds.length);
    }
  }

  @override
  void update(double dt, Random rnd) {
    _clock += dt;
    final f = dt * 30;
    for (final lane in _lanes) {
      lane.y += lane.speed / 5 * f;
      for (var i = 0; i < lane.angle.length; i++) {
        lane.angle[i] = (lane.angle[i] + lane.spin[i] / 10 * f) % 360;
      }
    }
    final up = _lanes[0], down = _lanes[1];
    while (up.y > 0) {
      for (var i = _perLane - 1; i > 0; i--) {
        up.kind[i] = up.kind[i - 1];
        up.angle[i] = up.angle[i - 1];
        up.spin[i] = up.spin[i - 1];
      }
      up.y -= _step;
      _newItem(rnd, up, 0);
    }
    while (down.y < -_step) {
      for (var i = 0; i < _perLane - 1; i++) {
        down.kind[i] = down.kind[i + 1];
        down.angle[i] = down.angle[i + 1];
        down.spin[i] = down.spin[i + 1];
      }
      down.y += _step;
      _newItem(rnd, down, _perLane - 1);
    }
    _target = _pairs(visibleOnly: true) > 0;
    _quiet = _target ? 0 : _quiet + dt;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    // 정답 연출: 똑같은 아이콘에 고리를 두르고 나머지는 흐리게
    final rk = _revealK();
    final pairs = rk > 0 ? _pairKinds() : const <int>{};
    for (var l = 0; l < 2; l++) {
      final lane = _lanes[l];
      final x = size.width / 2 + (l == 0 ? _laneOffset : -_laneOffset) * s;
      for (var i = 0; i < lane.kind.length; i++) {
        final k = lane.kind[i];
        if (k < 0) continue;
        final c = _center(lane, i);
        var a = _alpha(c);
        if (a <= 0) continue;
        final hl = a >= 0.35 && pairs.contains(k);
        if (!hl) a *= _dimmed(rk);
        final (type, color) = _kinds[k];
        _drawTurned(canvas, type, Offset(x, c * s), 26 * s,
            shapeColors[color].withValues(alpha: a), lane.angle[i] * pi / 180);
        if (hl) _drawRing(canvas, Offset(x, c * s), 36 * s, rk, s);
      }
    }
  }
}

// ───────────────────────── 같은 모양 3개 (ThreeItems) ─────────────────────────

/// 원본 ThreeItems: 가운데 2열 × 3칸, 아이콘 5종. 시작은 2칸만 차 있고
/// roundDelay마다 다음 칸(가장 오래된 칸)에 새 아이콘이 들어온다. 같은 아이콘이 3개 이상이면 정답.
/// 각 열의 아이콘은 가까운 플레이어 쪽을 향해 돌아가 있다.
class ThreeSameGame extends TimedMiniGame with _RevealClock {
  static const _kindCount = 5;
  final _items = List.filled(6, -1);
  int _cursor = 0;
  int _delay = 1000;
  double _quiet = 0;

  @override
  String get title => '같은 모양 3개';
  @override
  String get hint => '같은 모양이 3개 있을 때!';
  @override
  double get revealSeconds => 0.6;

  @override
  void init(Random rnd) {
    _delay = const [1500, 900, 500, 200][difficulty.clamp(0, 3)];
  }

  bool _hasThree() {
    final counts = List.filled(_kindCount, 0);
    for (final k in _items) {
      if (k >= 0 && ++counts[k] >= 3) return true;
    }
    return false;
  }

  List<int> _kindCounts() {
    final counts = List.filled(_kindCount, 0);
    for (final k in _items) {
      if (k >= 0) counts[k]++;
    }
    return counts;
  }

  /// 정답 연출에서 강조할 종류: 3개 이상인 종류, 없으면 가장 많은(2개) 종류
  Set<int> _shownKinds() {
    final counts = _kindCounts();
    final most = counts.reduce(max);
    if (most < 2) return const {};
    final need = min(most, 3);
    return {
      for (var k = 0; k < _kindCount; k++)
        if (counts[k] >= need) k,
    };
  }

  @override
  String? get answerText {
    final counts = _kindCounts();
    final three = [
      for (var k = 0; k < _kindCount; k++)
        if (counts[k] >= 3) '${_iconGlyphs[k]} ${counts[k]}개',
    ];
    if (three.isNotEmpty) return '${three.join(' · ')} 같음';
    return '같은 모양 최대 ${counts.reduce(max)}개';
  }

  @override
  void startRound(Random rnd) {
    _revealT = -1;
    _items.fillRange(0, 6, -1);
    _items[0] = rnd.nextInt(_kindCount);
    _items[1] = rnd.nextInt(_kindCount);
    _cursor = 2;
    target = false;
    _quiet = 0;
    timer(_delay, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    var kind = rnd.nextInt(_kindCount);
    if (_quiet >= _forceAfter) {
      // 보장: 다른 칸에 가장 많이 있는 아이콘을 넣는다 (몇 번이면 3개가 된다)
      final counts = List.filled(_kindCount, 0);
      for (var i = 0; i < 6; i++) {
        if (i != _cursor && _items[i] >= 0) counts[_items[i]]++;
      }
      kind = counts.indexOf(counts.reduce(max));
    }
    _items[_cursor] = kind;
    _cursor = (_cursor + 1) % 6;
    target = _hasThree();
    timer(_delay, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _quiet = target ? 0 : _quiet + dt;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    final (slots, side) = _slotLayout(size);
    // 정답 연출: 같은 모양(3개 또는 가장 많은 2개)에 고리, 나머지는 흐리게
    final rk = _revealK();
    final shown = rk > 0 ? _shownKinds() : const <int>{};
    for (var i = 0; i < 6; i++) {
      _drawSlot(canvas, slots[i], side, s);
      final k = _items[i];
      if (k < 0) continue;
      final (type, color) = _icons[k];
      final hl = shown.contains(k);
      final c = slots[i] + Offset(side / 2, side / 2);
      _drawTurned(canvas, type, c, side * 0.34,
          hl ? color : color.withValues(alpha: _dimmed(rk)),
          i < 3 ? pi / 2 : -pi / 2);
      if (hl) _drawRing(canvas, c, side * 0.46, rk, s);
    }
  }
}

// ───────────────────────── 서로 다른 5개 (FiveDifferent) ─────────────────────────

/// 원본 FiveDifferent: ThreeItems와 같은 2열 × 3칸, 아이콘 6종.
/// 시작은 2칸, roundDelay마다 한 칸씩 바뀐다. 서로 다른 아이콘이 5종 이상 보이면 정답.
class FiveDifferentGame extends TimedMiniGame with _RevealClock {
  static const _kindCount = 6;
  final _items = List.filled(6, -1);
  int _cursor = 0;
  int _delay = 1000;
  double _quiet = 0;

  @override
  String get title => '다 다른 모양';
  @override
  String get hint => '서로 다른 모양이 5개 이상일 때!';
  @override
  double get revealSeconds => 0.6;
  @override
  String? get answerText =>
      '서로 다른 모양 ${_items.where((k) => k >= 0).toSet().length}개 (5개부터)';

  @override
  void init(Random rnd) {
    _delay = const [1500, 900, 750, 500][difficulty.clamp(0, 3)];
  }

  @override
  void startRound(Random rnd) {
    _revealT = -1;
    _items.fillRange(0, 6, -1);
    _items[0] = rnd.nextInt(_kindCount);
    _items[1] = rnd.nextInt(_kindCount);
    _cursor = 2;
    target = false;
    _quiet = 0;
    timer(_delay, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    var kind = rnd.nextInt(_kindCount);
    if (_quiet >= _forceAfter) {
      // 보장: 다른 칸에 없는 아이콘을 넣는다 (서로 다른 종류 수가 줄지 않고 늘어난다)
      final others = {
        for (var i = 0; i < 6; i++)
          if (i != _cursor && _items[i] >= 0) _items[i],
      };
      final missing = [
        for (var k = 0; k < _kindCount; k++)
          if (!others.contains(k)) k,
      ];
      kind = pick(rnd, missing);
    }
    _items[_cursor] = kind;
    _cursor = (_cursor + 1) % 6;
    target = _items.where((k) => k >= 0).toSet().length >= 5;
    timer(_delay, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _quiet = target ? 0 : _quiet + dt;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    final (slots, side) = _slotLayout(size);
    // 정답 연출: 종류마다 처음 나온 하나에 고리, 겹치는 것은 흐리게
    final rk = _revealK();
    final seen = <int>{};
    for (var i = 0; i < 6; i++) {
      _drawSlot(canvas, slots[i], side, s);
      final k = _items[i];
      if (k < 0) continue;
      final (type, color) = _icons[k];
      final first = seen.add(k);
      final c = slots[i] + Offset(side / 2, side / 2);
      drawShape(canvas, type, c, side * 0.34,
          first ? color : color.withValues(alpha: _dimmed(rk)));
      if (first) _drawRing(canvas, c, side * 0.46, rk, s);
    }
  }
}

// ───────────────────────── + vs − (Positive) ─────────────────────────

/// 원본 Positive: 가운데에 +와 −가 격자로 깔려 있고(쉬움 5×7 ~ 매우 어려움 33×49),
/// 아주 짧은 간격으로 칸들이 대각선으로 흐르는 물결과 점점 커지는 편향에 따라 +/−로 바뀐다.
/// 한 칸은 바뀐 뒤 한동안(changeFrequency 틱 이상) 다시 바뀌지 않는다. +가 절반보다 많으면 정답.
class PlusMinusGame extends MiniGame with _RevealClock {
  /// 정답 연출: 기호들이 +는 한쪽 끝부터, −는 나머지로 모이는 시간, 그 뒤 진 쪽이 흐려지는 시간
  static const _gatherSec = 1.0, _dimSec = 0.3;

  int _cols = 5, _rows = 7;
  int _tickMs = 76; // 원본 timer(70)·timer(5~10)이 실제로 돌던 간격
  int _changeFrequency = 90;
  List<bool> _plus = [];
  List<int> _delay = [];
  double _bias = 0;
  double _clockMs = 0;
  double _acc = 0;
  bool _target = false;

  @override
  String get title => '+ vs −';
  @override
  String get hint => '+가 −보다 많을 때!';
  @override
  bool get isTarget => _target;
  @override
  double get revealSeconds => _gatherSec + _dimSec;

  int get _plusCount => _plus.where((p) => p).length;

  @override
  String? get answerText {
    final p = _plusCount, m = _plus.length - p;
    final verdict = p == m ? '같음' : (p > m ? '+ 많음' : '− 많음');
    return '+ $p개 · − $m개 → $verdict';
  }

  @override
  void init(Random rnd) {
    final d = difficulty.clamp(0, 3);
    _tickMs = const [76, 10, 10, 10][d];
    _changeFrequency = const [90, 70, 20, 10][d];
    _cols = const [5, 9, 17, 33][d];
    _rows = const [7, 13, 25, 49][d];
    final n = _cols * _rows;
    _plus = List.filled(n, false);
    _delay = List.generate(n, (_) => rnd.nextInt(_changeFrequency));
    _clockMs = rnd.nextDouble() * 100000;
  }

  @override
  void startRound(Random rnd) {
    _revealT = -1;
    for (var i = 0; i < _plus.length; i++) {
      _plus[i] = rnd.nextInt(10) < 3;
    }
    _bias = -200;
    _acc = 0;
    _target = false;
  }

  void _step(Random rnd) {
    _bias += 0.3;
    if (_bias > 100) _bias = 50;
    final phase = (_clockMs % 100000) / 500;
    var count = 0;
    var i = 0;
    for (var x = 0; x < _cols; x++) {
      for (var y = 0; y < _rows; y++) {
        final wave =
            min(2 + sin(4 * pi * (x + y) / (_cols + _rows) + phase), 2.55);
        var want = 100 * wave > rnd.nextInt(300) - _bias;
        if (_plus[i] != want) {
          if (_delay[i] <= 0) {
            _delay[i] = rnd.nextInt(50) + _changeFrequency;
          } else {
            want = !want; // 아직 잠겨 있다
          }
        }
        _plus[i] = want;
        if (want) count++;
        _delay[i]--;
        i++;
      }
    }
    _target = count * 2 > _plus.length;
  }

  @override
  void update(double dt, Random rnd) {
    _acc += dt * 1000;
    var steps = 0;
    while (_acc >= _tickMs && steps < 20) {
      _acc -= _tickMs;
      _clockMs += _tickMs;
      _step(rnd);
      steps++;
    }
    if (steps == 20) _acc = 0;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    final cell = min(size.width / _cols, (size.height - 80 * s) / _rows);
    final x0 = (size.width - _cols * cell) / 2;
    final y0 = 40 * s;
    final long = cell * 0.8, thick = max(cell * 0.24, 1.0);
    // 정답 연출: +는 판 한쪽 끝 줄부터, −는 그 뒤를 차례로 채우도록 모은다.
    // 칸 수가 홀수×홀수라 판의 가운데 선을 +가 넘으면 + 승. 그 뒤 진 쪽을 흐리게.
    final gather = _revealK(_gatherSec);
    final dim = _revealK(_dimSec, _gatherSec);
    final plusTotal = gather > 0 ? _plusCount : 0;
    var plusSeen = 0, minusSeen = 0;
    Offset cellCenter(int x, int y) =>
        Offset(x0 + (x + 0.5) * cell, y0 + (y + 0.5) * cell);
    final plus = Path(), minus = Path();
    var i = 0;
    for (var x = 0; x < _cols; x++) {
      for (var y = 0; y < _rows; y++) {
        var c = cellCenter(x, y);
        if (gather > 0) {
          final j = _plus[i] ? plusSeen++ : plusTotal + minusSeen++;
          c = Offset.lerp(c, cellCenter(j % _cols, j ~/ _cols), gather)!;
        }
        // 원본처럼 −는 논리 y 방향 막대 → 플레이어가 보기엔 가로 막대
        final bar = Rect.fromCenter(center: c, width: thick, height: long);
        if (_plus[i]) {
          plus
            ..addRect(bar)
            ..addRect(Rect.fromCenter(center: c, width: long, height: thick));
        } else {
          minus.addRect(bar);
        }
        i++;
      }
    }
    final plusWins = plusTotal * 2 > _plus.length;
    final minusWins = plusTotal * 2 < _plus.length;
    canvas.drawPath(
        plus,
        Paint()
          ..color = shapeColors[2]
              .withValues(alpha: minusWins ? 1 - 0.8 * dim : 1));
    canvas.drawPath(
        minus,
        Paint()
          ..color = shapeColors[1]
              .withValues(alpha: plusWins ? 1 - 0.8 * dim : 1));
    if (gather > 0) {
      // 절반 자리 표시선
      final midY = y0 + _rows * cell / 2;
      canvas.drawLine(
        Offset(x0 - 6 * s, midY),
        Offset(x0 + _cols * cell + 6 * s, midY),
        Paint()
          ..color = _white.withValues(alpha: gather)
          ..strokeWidth = 3 * s
          ..strokeCap = StrokeCap.round,
      );
    }
  }
}

// ───────────────────────── 원 찾기 (FindCircle) ─────────────────────────

class _Mover {
  _Mover(this.x, this.y, this.tx, this.ty, this.size, this.color);
  double x, y, tx, ty;
  double ax = 0, ay = 0;
  final double size;
  final Color color;
}

/// 원본 FindCircle: 200×300 영역 안에서 사각형 30~60개가 제각각 목표점을 향해 계속 떠다닌다.
/// 0.9초마다 1/6 확률로 빨간 작은 원이 어느 사각형 자리 "밑에" 생긴다(사각형이 비켜나야 보인다).
/// 원이 생기면 그 판이 끝날 때까지 정답이다.
class FindCircleGame extends TimedMiniGame with _RevealClock {
  static const _areaW = 200.0, _areaH = 300.0, _delayMs = 900;
  static const _colors = [
    Color(0xFF5CC8FF), // 파랑 (쉬움은 이 색만)
    Color(0xFF8CFF7A), // 초록
    Color(0xFFFFD25C), // 노랑 (보통은 여기까지)
    Color(0xFFFF5C8A), // 빨강 — 어려움부터 원과 같은 색 사각형도 나온다
    _white,
    _purple,
  ];
  static const _circleColor = Color(0xFFFF5C8A);

  final _boxes = <_Mover>[];
  Offset? _circle;
  int _iteration = 0;
  double _quiet = 0;

  @override
  String get title => '원 찾기';
  @override
  String get hint => '동그라미가 보이면!';
  @override
  double get revealSeconds => 0.6;

  @override
  void init(Random rnd) {
    final d = difficulty.clamp(0, 3);
    final count = const [30, 40, 50, 60][d];
    final colors = const [1, 3, 6, 6][d];
    _boxes
      ..clear()
      ..addAll([
        for (var i = 0; i < count; i++)
          _Mover(
            rnd.nextInt(_areaW.toInt()).toDouble(),
            rnd.nextInt(_areaH.toInt()).toDouble(),
            rnd.nextInt(_areaW.toInt()).toDouble(),
            rnd.nextInt(_areaH.toInt()).toDouble(),
            (20 + rnd.nextInt(40)).toDouble(),
            _colors[rnd.nextInt(colors)],
          ),
      ]);
  }

  @override
  void startRound(Random rnd) {
    _revealT = -1;
    _circle = null;
    target = false;
    _quiet = 0;
    timer(_delayMs, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    if (!target) {
      _iteration++;
      if ((_iteration > 2 && rnd.nextInt(6) == 1) || _quiet >= _forceAfter) {
        target = true;
        // 영역 안쪽에 있는 첫 사각형 자리에 원을 둔다 (그 사각형에 가려진 채 시작)
        final under = _boxes.where((b) =>
            b.x > 10 && b.x < _areaW - 10 && b.y > 10 && b.y < _areaH);
        _circle = under.isNotEmpty
            ? Offset(under.first.x, under.first.y)
            : Offset(randRange(rnd, 20, _areaW - 20),
                randRange(rnd, 20, _areaH - 20));
      }
    }
    timer(_delayMs, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _quiet = target ? 0 : _quiet + dt;
    final f = min(dt * 30, 3.0);
    for (final b in _boxes) {
      if ((b.x - b.tx).abs() < 5 && (b.y - b.ty).abs() < 5) {
        b.tx = (rnd.nextInt(_areaW.toInt() + 40) - 20).toDouble();
        b.ty = (rnd.nextInt(_areaH.toInt() + 40) - 20).toDouble();
      }
      // 원본: a = 0.9a + 0.1·sign(목표−위치), 위치 += a (프레임마다)
      b.ax += (0.1 * (b.tx - b.x).sign - 0.1 * b.ax) * f;
      b.ay += (0.1 * (b.ty - b.y).sign - 0.1 * b.ay) * f;
      b.x += b.ax * f;
      b.y += b.ay * f;
    }
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    final area = Rect.fromCenter(
        center: size.center(Offset.zero),
        width: _areaW * s,
        height: _areaH * s);
    canvas.save();
    canvas.clipRect(area);
    canvas.drawRect(area, Paint()..color = _wellColor);
    // 정답 연출: 사각형을 걷어 내(흐리게) 밑에 숨은 원이 있는지 보여 준다
    final rk = _revealK();
    final boxAlpha = 1 - 0.8 * rk;
    final black = Paint()..color = _black;
    final circle = _circle;
    if (circle != null) {
      final c = area.topLeft + circle * s;
      canvas.drawCircle(c, 11 * s, black);
      canvas.drawCircle(c, 10 * s, Paint()..color = _circleColor);
    }
    final boxBlack = Paint()..color = _black.withValues(alpha: boxAlpha);
    for (final b in _boxes) {
      final r = Rect.fromCenter(
          center: area.topLeft + Offset(b.x, b.y) * s,
          width: b.size * s,
          height: b.size * s);
      canvas.drawRect(r.inflate(s), boxBlack);
      canvas.drawRect(
          r, Paint()..color = b.color.withValues(alpha: boxAlpha));
    }
    if (circle != null) {
      final c = area.topLeft + circle * s;
      _drawRing(canvas, c, 17 * s, rk, s);
      // 걷힌 사각형 위로 원을 다시 또렷하게
      if (rk > 0) {
        canvas.drawCircle(
            c, 10 * s, Paint()..color = _circleColor.withValues(alpha: rk));
      }
    }
    canvas.restore();
  }
}

// ───────────────────────── 개수 비교 (CountShapes) ─────────────────────────

class _Thing extends _Mover {
  _Thing(super.x, super.y, super.tx, super.ty, super.size, super.color,
      this.type);
  final int type; // 0 세모, 1 네모, 2 동그라미
}

/// 원본 CountShapes: 180×180 영역에서 세모(빨강 계열)·네모(초록 계열)·동그라미(파랑 계열)가
/// 서로 밀어내며 떠다닌다. 판의 양쪽 끝에 각 플레이어를 향한 식("세모 > 5", "네모 = 동그라미" 등)이
/// 있고 roundDelay마다 새 식으로 바뀐다(1/3 확률로 참). 식이 맞으면 정답.
class CountShapesGame extends TimedMiniGame with _RevealClock {
  static const _area = 180.0;
  static const _glyphs = ['▲', '■', '●'];

  /// 정답 연출에서 식의 왼쪽·오른쪽 항을 한 줄씩 세워 두는 영역 안 y (판 가운데 쪽)
  static const _rowLeftY = 48.0, _rowRightY = 92.0;
  static const _eq = 0, _gt = 1, _lt = 2;
  static const _typeColors = [
    Color(0xFFFF5C8A), // 세모
    Color(0xFF8CFF7A), // 네모
    Color(0xFF5CC8FF), // 동그라미
  ];

  int _maxPerType = 10, _delay = 3000, _minBright = 100;
  final _counts = [0, 0, 0];
  List<_Thing> _things = [];
  int _left = 0, _right = 0, _op = _eq;
  bool _rightIsNumber = true;
  double _quiet = 0;

  @override
  String get title => '개수 세기';
  @override
  String get hint => '개수 비교식이 맞을 때!';
  @override
  double get revealSeconds => 1.0;

  /// 실제 개수와 실제 대소, 보여 준 식이 맞는지. 예: '▲ 4개 < 5 → 틀림'
  @override
  String? get answerText {
    final a = _counts[_left];
    final b = _rightIsNumber ? _right : _counts[_right];
    final rel = a == b ? '=' : (a > b ? '>' : '<');
    final rhs = _rightIsNumber ? '$_right' : '${_glyphs[_right]} $b개';
    final ok = _equationHolds() ? '맞음' : '틀림';
    return '${_glyphs[_left]} $a개 $rel $rhs → $ok';
  }

  @override
  void init(Random rnd) {
    final d = difficulty.clamp(0, 3);
    _maxPerType = const [5, 7, 10, 15][d];
    _delay = const [5000, 3000, 3000, 3000][d];
    _minBright = const [254, 200, 150, 100][d];
  }

  @override
  void startRound(Random rnd) {
    _revealT = -1;
    final half = _maxPerType ~/ 2;
    for (var t = 0; t < 3; t++) {
      _counts[t] = rnd.nextInt(half) + half;
    }
    _things = [
      for (var t = 0; t < 3; t++)
        for (var i = 0; i < _counts[t]; i++)
          _Thing(
            rnd.nextInt(_area.toInt()).toDouble(),
            rnd.nextInt(_area.toInt()).toDouble(),
            rnd.nextInt(_area.toInt()).toDouble(),
            rnd.nextInt(_area.toInt()).toDouble(),
            (20 + rnd.nextInt(10)).toDouble(),
            Color.lerp(
                _black,
                _typeColors[t],
                (rnd.nextInt(255 - _minBright) + _minBright) / 255)!,
            t,
          ),
    ]..shuffle(rnd); // 원본 objOrder: 겹치는 순서를 섞는다
    _quiet = 0;
    _makeEquation(rnd, false);
    target = false;
    timer(_delay, progress: true);
  }

  void _makeEquation(Random rnd, bool truth) {
    _left = rnd.nextInt(3);
    final v0 = _counts[_left];
    _rightIsNumber = true;
    _right = rnd.nextInt(_maxPerType - 3) + 3;
    var v1 = _right;
    if (rnd.nextInt(5) < 2) {
      _rightIsNumber = false;
      do {
        _right = rnd.nextInt(3);
      } while (_right == _left);
      v1 = _counts[_right];
    }
    if (truth) {
      if (_rightIsNumber && rnd.nextInt(3) == 1) {
        _right = v0;
        _op = _eq;
      } else {
        _op = v0 == v1 ? _eq : (v0 < v1 ? _lt : _gt);
      }
    } else {
      if (_rightIsNumber && rnd.nextInt(4) == 1) {
        _right = v0 + rnd.nextInt(2) * 2 - 1;
        _op = _eq;
      } else if (v0 == v1) {
        _op = rnd.nextBool() ? _lt : _gt;
      } else if (v0 < v1) {
        _op = rnd.nextBool() ? _eq : _gt;
      } else {
        _op = rnd.nextBool() ? _lt : _eq;
      }
    }
  }

  bool _equationHolds() {
    final a = _counts[_left];
    final b = _rightIsNumber ? _right : _counts[_right];
    return switch (_op) { _eq => a == b, _gt => a > b, _ => a < b };
  }

  @override
  void onTimer(Random rnd) {
    _makeEquation(rnd, rnd.nextInt(3) == 1 || _quiet >= _forceAfter);
    target = _equationHolds();
    timer(_delay, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _quiet = target ? 0 : _quiet + dt;
    final f = min(dt * 30, 2.0);
    for (final a in _things) {
      if ((a.x - a.tx).abs() < 10 && (a.y - a.ty).abs() < 10) {
        a.tx = (rnd.nextInt(_area.toInt() - 20) + 10).toDouble();
        a.ty = (rnd.nextInt(_area.toInt() - 20) + 10).toDouble();
      }
      // 원본: a = 0.9a + 0.3·sign(목표−위치)
      a.ax += (0.3 * (a.tx - a.x).sign - 0.1 * a.ax) * f;
      a.ay += (0.3 * (a.ty - a.y).sign - 0.1 * a.ay) * f;
      for (final b in _things) {
        final dx = a.x - b.x, dy = a.y - b.y;
        if (identical(a, b) || dx.abs() >= 25 || dy.abs() >= 25) continue;
        a.ax -= 0.03 * (-dx.sign * 25 - dx) * f;
        a.ay -= 0.03 * (-dy.sign * 25 - dy) * f;
      }
      if (a.x < 10) a.ax = a.ax.abs();
      if (a.x > _area - 10) a.ax = -a.ax.abs();
      if (a.y < 10) a.ay = a.ay.abs();
      if (a.y > _area - 10) a.ay = -a.ay.abs();
      a.x += a.ax * 0.2 * f;
      a.y += a.ay * 0.2 * f;
    }
  }

  static void _drawThing(
      Canvas canvas, int type, Offset c, double size, Color color, double s,
      {double alpha = 1}) {
    void one(double sz, Paint p) {
      switch (type) {
        case 0:
          canvas.drawPath(
              Path()
                ..moveTo(c.dx - sz / 2, c.dy + sz / 2)
                ..lineTo(c.dx, c.dy - sz / 2)
                ..lineTo(c.dx + sz / 2, c.dy + sz / 2)
                ..close(),
              p);
        case 1:
          canvas.drawRect(Rect.fromCenter(center: c, width: sz, height: sz), p);
        default:
          canvas.drawCircle(c, sz / 2, p);
      }
    }

    one(size + 2 * s, Paint()..color = _black.withValues(alpha: alpha));
    one(size, Paint()..color = color.withValues(alpha: alpha));
  }

  /// 한 플레이어 쪽 식 (100×45 단위). [angle]로 그 플레이어를 향하게 돌린다.
  void _drawEquation(Canvas canvas, Offset center, double angle, double s) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 100 * s, height: 45 * s),
          Radius.circular(6 * s)),
      Paint()..color = _wellColor,
    );
    _drawThing(canvas, _left, Offset(-30 * s, 0), 30 * s, _typeColors[_left], s);
    drawText(canvas, const ['=', '>', '<'][_op], Offset.zero, size: 30 * s);
    if (_rightIsNumber) {
      drawText(canvas, '$_right', Offset(25 * s, 0), size: 30 * s);
    } else {
      _drawThing(
          canvas, _right, Offset(30 * s, 0), 30 * s, _typeColors[_right], s);
    }
    canvas.restore();
  }

  /// 정답 연출: 식에 나온 모양을 한 줄씩 세워(왼쪽 항은 위 줄, 오른쪽 항은 아래 줄) 길이로 비교하게 한다.
  /// 오른쪽 항이 숫자면 그 수만큼 빈 동그라미를 세운다. 식에 없는 모양은 흐려진다. [k]는 0~1 진행도.
  void _renderCountReveal(Canvas canvas, Offset origin, double s, double k) {
    final rightType = _rightIsNumber ? -1 : _right;
    final nLeft = _counts[_left];
    final nRight = _rightIsNumber ? _right : _counts[_right];
    final most = max(max(nLeft, nRight), 1);
    final step = min(24.0, 168 / most);
    final startX = (_area - most * step) / 2 + step / 2;
    final rowSize = min(22.0, step * 0.8);
    // 두 줄의 바탕 (같은 길이라 줄 길이를 바로 비교할 수 있다)
    final band = Paint()..color = _wellColor.withValues(alpha: 0.85 * k);
    for (final y in const [_rowLeftY, _rowRightY]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(origin.dx + (startX - step / 2 - 4) * s,
                origin.dy + (y - 16) * s, (most * step + 8) * s, 32 * s),
            Radius.circular(6 * s)),
        band,
      );
    }
    // 식에 없는 모양은 제자리에서 흐리게
    for (final t in _things) {
      if (t.type == _left || t.type == rightType) continue;
      _drawThing(canvas, t.type, origin + Offset(t.x, t.y) * s, t.size * s,
          t.color, s,
          alpha: 1 - 0.85 * k);
    }
    // 식에 나온 모양은 줄로 모은다
    var rankLeft = 0, rankRight = 0;
    for (final t in _things) {
      final isLeft = t.type == _left;
      if (!isLeft && t.type != rightType) continue;
      final rank = isLeft ? rankLeft++ : rankRight++;
      final to =
          Offset(startX + rank * step, isLeft ? _rowLeftY : _rowRightY);
      final at = Offset.lerp(Offset(t.x, t.y), to, k)!;
      _drawThing(canvas, t.type, origin + at * s,
          (t.size + (rowSize - t.size) * k) * s,
          Color.lerp(t.color, _typeColors[t.type], k)!, s);
    }
    if (_rightIsNumber) {
      final ring = Paint()
        ..color = _white.withValues(alpha: k)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * s;
      for (var i = 0; i < nRight; i++) {
        canvas.drawCircle(origin + Offset(startX + i * step, _rowRightY) * s,
            rowSize * 0.4 * s, ring);
      }
    }
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    final origin =
        Offset(size.width / 2 - _area / 2 * s, size.height - (20 + _area) * s);
    final rect = origin & Size(_area * s, _area * s);
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(rect, Paint()..color = _slotColor);
    final rk = _revealK(0.9);
    if (rk <= 0) {
      for (final t in _things) {
        _drawThing(canvas, t.type, origin + Offset(t.x, t.y) * s, t.size * s,
            t.color, s);
      }
    } else {
      _renderCountReveal(canvas, origin, s, rk);
    }
    canvas.restore();
    // 원본처럼 영역 위쪽 띠의 양 끝에, 각 플레이어를 향해 하나씩
    _drawEquation(
        canvas, Offset(size.width - 62.5 * s, 60 * s), -pi / 2, s);
    _drawEquation(canvas, Offset(62.5 * s, 60 * s), pi / 2, s);
  }
}

// ───────────────────────── 주사위 (Dice) ─────────────────────────

/// 원본 Dice: 2열 × 3칸에 두 색 주사위. 시작은 한 색 주사위 2개.
/// roundDelay마다 가장 오래된 칸에 새 주사위를 던지는데, 합이 맞지 않으면 모자란 쪽 색으로 다시 던진다.
/// 4번째 던지기부터는 절반 확률로 합을 맞추려 한다. 두 색의 눈 합이 같으면 정답.
class DiceGame extends TimedMiniGame {
  static const _red = Color(0xFFFF5C8A), _blue = Color(0xFF3A7BEB);
  /// -1 빈칸, 0~5 빨강 1~6, 6~11 파랑 1~6
  final _items = List.filled(6, -1);
  int _cursor = 0, _counter = 0, _delay = 1000;
  double _quiet = 0;

  @override
  String get title => '주사위';
  @override
  String get hint => '빨강 합 = 파랑 합일 때!';

  /// 두 색의 눈 합. 예: '빨강 9 · 파랑 7 → 다름'
  @override
  String? get answerText {
    var red = 0, blue = 0;
    for (final it in _items) {
      if (it < 0) continue;
      if (it < 6) {
        red += it + 1;
      } else {
        blue += it - 5;
      }
    }
    return '빨강 $red · 파랑 $blue → ${red == blue ? '같음' : '다름'}';
  }

  @override
  void init(Random rnd) {
    _delay = const [4000, 2500, 1700, 1000][difficulty.clamp(0, 3)];
  }

  /// 빨강 합 − 파랑 합
  int _sum() {
    var sum = 0;
    for (final it in _items) {
      if (it < 0) continue;
      sum += it < 6 ? it + 1 : -(it - 5);
    }
    return sum;
  }

  int _throw(Random rnd) {
    final d = difficulty.clamp(0, 3);
    var v = rnd.nextInt(12);
    // 쉬움·보통은 5·6이 덜 나온다 (쉬움은 한 번 더)
    if (d <= 1 && v % 6 + 1 > 4) v = rnd.nextInt(12);
    if (d == 0 && v % 6 + 1 > 4) v = rnd.nextInt(12);
    return v;
  }

  @override
  void startRound(Random rnd) {
    _counter = 0;
    _items.fillRange(0, 6, -1);
    _items[0] = rnd.nextInt(6);
    _items[1] = rnd.nextInt(6);
    _cursor = 2;
    target = false;
    _quiet = 0;
    timer(_delay, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    _counter++;
    final tryZero = _counter > 3 && rnd.nextBool();
    _items[_cursor] = _throw(rnd);
    if (tryZero) {
      for (var tries = 20; _sum() != 0 && tries > 0; tries--) {
        _items[_cursor] = rnd.nextInt(12);
      }
    }
    if (_quiet >= _forceAfter && _sum() != 0) {
      // 보장: 나머지 칸 합을 정확히 메우는 주사위가 있으면 그것을 놓는다
      _items[_cursor] = -1;
      final rest = _sum();
      if (rest >= 1 && rest <= 6) {
        _items[_cursor] = 5 + rest; // 파랑 rest
      } else if (rest <= -1 && rest >= -6) {
        _items[_cursor] = -rest - 1; // 빨강 −rest
      } else {
        _items[_cursor] = _throw(rnd);
      }
    }
    final sum = _sum();
    if (sum != 0) {
      // 모자란 쪽 색으로 다시 던진다
      var v = rnd.nextInt(6);
      if (v > 4 && difficulty <= 1) v = rnd.nextInt(6);
      _items[_cursor] = sum > 0 ? v + 6 : v;
    }
    _cursor = (_cursor + 1) % 6;
    target = _sum() == 0;
    timer(_delay, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _quiet = target ? 0 : _quiet + dt;
  }

  static const _pips = {
    1: [(0, 0)],
    2: [(-1, -1), (1, 1)],
    3: [(-1, -1), (0, 0), (1, 1)],
    4: [(-1, -1), (1, -1), (-1, 1), (1, 1)],
    5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)],
    6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)],
  };

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    final (slots, side) = _slotLayout(size);
    final die = min(64 * s, side * 0.9);
    final white = Paint()..color = _white;
    for (var i = 0; i < 6; i++) {
      _drawSlot(canvas, slots[i], side, s);
      final it = _items[i];
      if (it < 0) continue;
      final c = slots[i] + Offset(side / 2, side / 2);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: c, width: die, height: die),
              Radius.circular(die * 0.18)),
          Paint()..color = it < 6 ? _red : _blue);
      for (final (x, y) in _pips[it % 6 + 1]!) {
        canvas.drawCircle(
            c + Offset(x * die * 0.26, y * die * 0.26), die * 0.09, white);
      }
    }
  }
}

// ───────────────────────── 슬픈 얼굴 (FrownySmiley) ─────────────────────────

/// 원본 FrownySmiley: 4×6 = 24개의 웃는 얼굴(색·방향 제각각). 판 시작 후 약 4초가 지나면
/// 0.2초마다 1/6 확률로 하나가 찡그린 얼굴로 바뀌어 10틱(약 2초) 동안 있다가 돌아오고,
/// 다시 10틱 쉰다. 얼굴들은 난이도에 따라 가끔(매우 어려움은 자주) 90° 단위로 돌아간다.
class SadFaceGame extends TimedMiniGame with _RevealClock {
  static const _cols = 4, _rows = 6, _n = _cols * _rows;
  static const _tickMs = 200, _maxFrownTicks = 10;

  final _smiling = List.filled(_n, true);
  final _turn = List.filled(_n, 0);
  final _colors = List<Color>.filled(_n, _white);
  int _changeFrequency = 150;
  int _frownTicks = 0;

  @override
  String get title => '슬픈 얼굴';
  @override
  String get hint => '슬픈 얼굴이 있을 때!';
  @override
  double get revealSeconds => 0.6;

  @override
  void init(Random rnd) {
    _changeFrequency = const [150, 50, 30, 5][difficulty.clamp(0, 3)];
  }

  @override
  void startRound(Random rnd) {
    _revealT = -1;
    for (var i = 0; i < _n; i++) {
      _smiling[i] = true;
      _turn[i] = rnd.nextInt(4);
      _colors[i] = HSVColor.fromAHSV(1, rnd.nextDouble() * 360,
              randRange(rnd, 0.45, 0.85), randRange(rnd, 0.8, 1))
          .toColor();
    }
    _frownTicks = -20;
    target = false;
    timer(_tickMs);
  }

  @override
  void onTimer(Random rnd) {
    for (var i = 0; i < _n; i++) {
      if (!_smiling[i] && _frownTicks >= _maxFrownTicks) {
        _smiling[i] = true;
        _frownTicks = -10;
      }
      if (rnd.nextInt(_changeFrequency) == 1) _turn[i] = rnd.nextInt(4);
    }
    if (_frownTicks == 0 && rnd.nextInt(6) == 0) {
      _smiling[rnd.nextInt(_n)] = false;
      _frownTicks = 1;
      target = true;
    } else if (_frownTicks > 0) {
      _frownTicks++;
      target = true;
    } else {
      if (_frownTicks < 0) _frownTicks++;
      target = false;
    }
    timer(_tickMs);
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    final cell = 48 * s;
    final x0 = size.width / 2 - _cols * cell / 2;
    final y0 = size.height / 2 - _rows * cell / 2;
    final r = cell * 0.44;
    // 정답 연출: 슬픈 얼굴에 고리, 웃는 얼굴은 흐리게
    final rk = _revealK();
    final dark = Paint()..color = AppColors.board;
    final mouth = Paint()
      ..color = AppColors.board
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.14
      ..strokeCap = StrokeCap.round;
    var i = 0;
    for (var x = 0; x < _cols; x++) {
      for (var y = 0; y < _rows; y++) {
        final c = Offset(x0 + (x + 0.5) * cell, y0 + (y + 0.5) * cell);
        final a = _smiling[i] ? _dimmed(rk) : 1.0;
        dark.color = AppColors.board.withValues(alpha: a);
        mouth.color = AppColors.board.withValues(alpha: a);
        if (!_smiling[i]) _drawRing(canvas, c, cell * 0.5, rk, s);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(_turn[i] * pi / 2);
        canvas.drawCircle(
            Offset.zero, r, Paint()..color = _colors[i].withValues(alpha: a));
        canvas.drawCircle(Offset(-r * 0.36, -r * 0.28), r * 0.13, dark);
        canvas.drawCircle(Offset(r * 0.36, -r * 0.28), r * 0.13, dark);
        if (_smiling[i]) {
          canvas.drawArc(
              Rect.fromCenter(
                  center: Offset(0, r * 0.05), width: r * 1.1, height: r * 0.8),
              pi * 0.15,
              pi * 0.7,
              false,
              mouth);
        } else {
          canvas.drawArc(
              Rect.fromCenter(
                  center: Offset(0, r * 0.62), width: r * 1.1, height: r * 0.8),
              pi * 1.15,
              pi * 0.7,
              false,
              mouth);
        }
        canvas.restore();
        i++;
      }
    }
  }
}

// ───────────────────────── 흰색 (White) ─────────────────────────

/// 원본 White: 가운데 판이 어둡게 있다가 2~5초(그 뒤로는 0.5~5.5초) 뒤 판 전체가 하얗게 바뀐다.
/// 하얀 시간은 쉬움 2초 · 보통 0.7초 · 어려움 0.35초 · 매우 어려움 0.25초.
class WhiteGame extends TimedMiniGame {
  int _delay = 1000;

  @override
  String get title => '흰색';
  @override
  String get hint => '판이 하얗게 되면!';

  @override
  void init(Random rnd) {
    _delay = const [2000, 700, 350, 250][difficulty.clamp(0, 3)];
  }

  @override
  void startRound(Random rnd) {
    target = false;
    timer(rnd.nextInt(3000) + 2000);
  }

  @override
  void onTimer(Random rnd) {
    if (!target) {
      target = true;
      timer(_delay + rnd.nextInt(50), progress: true);
    } else {
      target = false;
      timer(rnd.nextInt(5000) + 500);
    }
  }

  @override
  void render(Canvas canvas, Size size) {
    if (target) {
      canvas.drawRect(Offset.zero & size, Paint()..color = _white);
    }
  }
}

// ───────────────────────── 한 줄 만들기 (ThreeInALine / FourInALine) ─────────────────────────

/// 원본 ThreeInALine: 3×3 판에 O·X가 번갈아 아무 빈칸에 하나씩 놓인다(시작은 1개).
/// 원본 FourInALine: 7열 × 5줄 판에 빨강·노랑이 번갈아 아무 열에 떨어진다(시작은 4개).
/// 판마다 떨어지는 방향이 두 플레이어 쪽으로 번갈아 바뀐다.
/// 판이 다 차면 새로 시작한다. 같은 것이 [need]개 한 줄(가로·세로·대각선)이면 정답.
class LineUpGame extends TimedMiniGame with _RevealClock {
  LineUpGame.three()
      : cols = 3,
        rows = 3,
        need = 3,
        gravity = false;
  LineUpGame.four()
      : cols = 7,
        rows = 5,
        need = 4,
        gravity = true;

  final int cols, rows, need;
  final bool gravity;

  /// 원본 순서: [x * rows + y], 0 빈칸 · 1 · 2
  late List<int> _cells = List.filled(cols * rows, 0);
  int _next = 1;
  int _dir = -1;
  int _delay = 1000;
  double _quiet = 0;

  @override
  String get title => need == 3 ? '3목' : '4목';
  @override
  String get hint =>
      need == 3 ? '같은 표시 3개가 한 줄일 때!' : '같은 색 4개가 한 줄일 때!';
  @override
  double get revealSeconds => 0.6;

  @override
  void init(Random rnd) {
    final d = difficulty.clamp(0, 3);
    _delay = need == 3
        ? const [1100, 800, 500, 300][d]
        : const [700, 500, 350, 250][d];
  }

  int _at(int x, int y) => _cells[x * rows + y];

  /// 이번 차례에 놓을 수 있는 칸 (중력이면 각 열의 가장 아래 빈칸)
  List<int> _options() {
    if (!gravity) {
      return [
        for (var i = 0; i < _cells.length; i++)
          if (_cells[i] == 0) i,
      ];
    }
    final out = <int>[];
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        if (_at(x, y) == 0) {
          out.add(x * rows + y);
          break;
        }
      }
    }
    return out;
  }

  void _place(Random rnd) {
    final options = _options();
    if (options.isNotEmpty) _cells[pick(rnd, options)] = _next;
    _next = 3 - _next;
  }

  void _reset(Random rnd) {
    _cells = List.filled(cols * rows, 0);
    if (gravity) {
      for (var i = 0; i < 4; i++) {
        _place(rnd);
      }
      _dir = -_dir;
    } else {
      _place(rnd);
    }
  }

  bool _hasLine() {
    const dirs = [(1, 1), (0, 1), (-1, 1), (1, 0)];
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        final v = _at(x, y);
        if (v == 0) continue;
        for (final (dx, dy) in dirs) {
          var k = 1;
          while (k < need) {
            final nx = x + dx * k, ny = y + dy * k;
            if (nx < 0 || ny < 0 || nx >= cols || ny >= rows) break;
            if (_at(nx, ny) != v) break;
            k++;
          }
          if (k == need) return true;
        }
      }
    }
    return false;
  }

  /// 한 줄을 이룬 칸 번호들 (정답 연출용, [_hasLine]과 같은 방식으로 찾는다)
  Set<int> _lineCells() {
    const dirs = [(1, 1), (0, 1), (-1, 1), (1, 0)];
    final out = <int>{};
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        final v = _at(x, y);
        if (v == 0) continue;
        for (final (dx, dy) in dirs) {
          var k = 1;
          while (k < need) {
            final nx = x + dx * k, ny = y + dy * k;
            if (nx < 0 || ny < 0 || nx >= cols || ny >= rows) break;
            if (_at(nx, ny) != v) break;
            k++;
          }
          if (k == need) {
            for (var j = 0; j < need; j++) {
              out.add((x + dx * j) * rows + (y + dy * j));
            }
          }
        }
      }
    }
    return out;
  }

  @override
  void startRound(Random rnd) {
    _revealT = -1;
    _reset(rnd);
    target = false;
    _quiet = 0;
    timer(_delay);
  }

  @override
  void onTimer(Random rnd) {
    final options = _options();
    if (options.isEmpty) {
      _next = 3 - _next;
      _reset(rnd);
    } else {
      var choice = pick(rnd, options);
      if (_quiet >= _forceAfter) {
        // 보장: 이번 차례로 줄이 완성되는 칸이 있으면 그 칸에 놓는다
        for (final o in options) {
          _cells[o] = _next;
          final done = _hasLine();
          _cells[o] = 0;
          if (done) {
            choice = o;
            break;
          }
        }
      }
      _cells[choice] = _next;
      _next = 3 - _next;
    }
    target = _hasLine();
    timer(_delay);
  }

  @override
  void tick(double dt, Random rnd) {
    _quiet = target ? 0 : _quiet + dt;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    // 원본 배치: 줄(y)은 논리 x 방향(플레이어 쪽), 열(x)은 논리 y 방향
    final r = (need == 3 ? 25 : 18) * s;
    Offset at(int x, int y) {
      final yy = _dir == -1 ? rows - 1 - y : y;
      return Offset(size.width / 2 - rows * r + r + yy * 2 * r,
          size.height / 2 - cols * r + r + x * 2 * r);
    }

    // 정답 연출: 한 줄을 이룬 칸에 고리, 나머지 표시는 흐리게
    final rk = _revealK();
    final line = rk > 0 ? _lineCells() : const <int>{};
    if (need == 3) {
      _renderThree(canvas, s, r, at, rk, line);
    } else {
      _renderFour(canvas, size, s, r, at, rk, line);
    }
  }

  void _renderThree(Canvas canvas, double s, double r,
      Offset Function(int, int) at, double rk, Set<int> line) {
    final cellPaint = Paint()..color = _slotColor;
    final ring = Paint()
      ..color = shapeColors[1]
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9 * s;
    final cross = Paint()
      ..color = shapeColors[0]
      ..strokeWidth = 9 * s
      ..strokeCap = StrokeCap.round;
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        final c = at(x, y);
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(center: c, width: 1.9 * r, height: 1.9 * r),
                Radius.circular(6 * s)),
            cellPaint);
        final inLine = line.contains(x * rows + y);
        final a = inLine ? 1.0 : _dimmed(rk);
        ring.color = shapeColors[1].withValues(alpha: a);
        cross.color = shapeColors[0].withValues(alpha: a);
        if (inLine) _drawRing(canvas, c, r * 0.92, rk, s);
        switch (_at(x, y)) {
          case 1:
            canvas.drawCircle(c, r * 0.62, ring);
          case 2:
            final d = r * 0.6;
            canvas.drawLine(c + Offset(-d, -d), c + Offset(d, d), cross);
            canvas.drawLine(c + Offset(d, -d), c + Offset(-d, d), cross);
        }
      }
    }
  }

  void _renderFour(Canvas canvas, Size size, double s, double r,
      Offset Function(int, int) at, double rk, Set<int> line) {
    final board = Rect.fromCenter(
        center: size.center(Offset.zero),
        width: rows * 2 * r + 8 * s,
        height: cols * 2 * r + 8 * s);
    canvas.drawRRect(
        RRect.fromRectAndRadius(board, Radius.circular(8 * s)),
        Paint()..color = const Color(0xFF2C3E9E));
    const red = Color(0xFFFF5C8A), yellow = Color(0xFFFFD25C);
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        final c = at(x, y);
        final v = _at(x, y);
        final inLine = line.contains(x * rows + y);
        // 빈칸은 그대로, 줄에 들지 않은 말은 우물 색 쪽으로 흐리게
        final dim = v == 0 || inLine ? 0.0 : 0.75 * rk;
        final color = Color.lerp(
            switch (v) { 1 => red, 2 => yellow, _ => _wellColor },
            _wellColor,
            dim)!;
        canvas.drawCircle(c, r * 0.86, Paint()..color = color);
        if (v != 0) {
          canvas.drawCircle(c, r * 0.5,
              Paint()..color = Color.lerp(color, _black, 0.15)!);
        }
        if (inLine) _drawRing(canvas, c, r * 0.95, rk, s);
      }
    }
  }
}
