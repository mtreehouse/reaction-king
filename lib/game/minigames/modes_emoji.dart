import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme.dart';
import 'minigame.dart';

// 이모지(동물·사물·탈것) 계열 미니게임
//
// 좌표는 원본과 같은 단위를 쓴다: s = size.height / 320 (원본 pixelScale),
// 원본 화면 중심 = size 중심.

// ───────────────────────── 이모지 그리기 도우미 ─────────────────────────

final Map<String, TextPainter> _emojiCache = {};

TextPainter _emojiPainter(String emoji, double fontSize) {
  final key = '$emoji|${fontSize.toStringAsFixed(1)}';
  final cached = _emojiCache[key];
  if (cached != null) return cached;
  if (_emojiCache.length > 400) _emojiCache.clear();
  final tp = TextPainter(
    text: TextSpan(
      text: emoji,
      style: TextStyle(
        fontSize: fontSize,
        color: Colors.white,
        height: 1.0,
        leadingDistribution: TextLeadingDistribution.even,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout();
  _emojiCache[key] = tp;
  return tp;
}

/// [center]에 이모지를 그린다. [tint]가 있으면 그 한 가지 색의 실루엣으로 그린다.
/// (원본의 LightingColorFilter로 검은 실루엣을 한 색으로 칠하던 것과 같은 효과)
void _paintEmoji(
  Canvas canvas,
  String emoji,
  Offset center,
  double fontSize, {
  double angle = 0,
  Color? tint,
}) {
  final tp = _emojiPainter(emoji, fontSize);
  canvas.save();
  canvas.translate(center.dx, center.dy);
  if (angle != 0) canvas.rotate(angle);
  if (tint != null) {
    canvas.saveLayer(
      Rect.fromCenter(
          center: Offset.zero, width: tp.width + 4, height: tp.height + 4),
      Paint()..colorFilter = ColorFilter.mode(tint, BlendMode.srcIn),
    );
  }
  tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  if (tint != null) canvas.restore();
  canvas.restore();
}

int _level(int difficulty) => difficulty.clamp(0, 3);

// ───────────────────────── 판다? (FindThePanda) ─────────────────────────

/// 4×6 칸에 소·코끼리·하마·코뿔소·양이 제각각 돌아간 채 놓여 있다.
/// 0.2초마다 가끔 한 칸이 판다로 바뀌고, 판다는 2초 동안 머문 뒤 다른 동물로 돌아간다.
class PandaGame extends TimedMiniGame {
  static const _cols = 4, _rows = 6;
  static const _others = ['🐮', '🐘', '🦛', '🦏', '🐑'];
  static const _panda = '🐼';
  static const _pandaType = 5;

  /// 원본 roundDelay (모든 난이도 200ms)
  static const _stepMs = 200;

  /// 판다가 머무는 틱 수 (원본 maxFrownTicks)
  static const _pandaTicks = 10;

  /// 판다가 나올 수 있게 된 뒤 이만큼 틱이 지나도 안 나오면 억지로 낸다 (20초 안 보장)
  static const _maxIdleTicks = 50;

  final List<int> _type = List.filled(_cols * _rows, 0);
  final List<int> _turn = List.filled(_cols * _rows, 0);

  /// 칸마다 틱당 1/n 확률로 방향이 바뀐다 (원본 changeFrequency)
  int _changeFreq = 20;

  /// 음수: 판다가 다시 나오기까지 기다리는 틱, 양수: 판다가 나와 있는 틱 (원본 currentFrownTicks)
  int _pandaClock = 0;
  int _idle = 0;

  @override
  String get title => '판다?';
  @override
  String get hint => '판다가 보이면!';

  @override
  void init(Random rnd) {
    _changeFreq = const [50, 20, 10, 5][_level(difficulty)];
  }

  @override
  void startRound(Random rnd) {
    for (var i = 0; i < _type.length; i++) {
      _type[i] = rnd.nextInt(_others.length);
      _turn[i] = rnd.nextInt(4);
    }
    _pandaClock = -20;
    _idle = 0;
    target = false;
    timer(_stepMs);
  }

  @override
  void onTimer(Random rnd) {
    for (var i = 0; i < _type.length; i++) {
      if (_type[i] == _pandaType && _pandaClock >= _pandaTicks) {
        _type[i] = rnd.nextInt(_others.length);
        _pandaClock = -10;
      }
      if (rnd.nextInt(_changeFreq) == 1) _turn[i] = rnd.nextInt(4);
    }

    if (_pandaClock == 0 &&
        (rnd.nextInt(6) == 0 || _idle >= _maxIdleTicks)) {
      _type[rnd.nextInt(_type.length)] = _pandaType;
      _pandaClock = 1;
      _idle = 0;
      target = true;
    } else if (_pandaClock > 0) {
      _pandaClock++;
      target = true;
    } else {
      if (_pandaClock < 0) {
        _pandaClock++;
      } else {
        _idle++;
      }
      target = false;
    }
    timer(_stepMs);
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    final cell = min(48 * s, min(size.width / 4.2, size.height / 6.2));
    final origin = size.center(Offset.zero) -
        Offset(_cols * cell / 2, _rows * cell / 2);
    var i = 0;
    for (var col = 0; col < _cols; col++) {
      for (var row = 0; row < _rows; row++) {
        final emoji = _type[i] == _pandaType ? _panda : _others[_type[i]];
        _paintEmoji(
          canvas,
          emoji,
          origin + Offset((col + 0.5) * cell, (row + 0.5) * cell),
          cell * 0.78,
          angle: _turn[i] * pi / 2,
        );
        i++;
      }
    }
  }
}

// ───────────────────────── 탈것 찾기 (CarsFind) / 동물 찾기 (SilFindAnimal) ─────────────────────────

/// `modes.dart`가 부르는 이름을 지키기 위한 껍데기.
/// 탈것 찾기와 동물 찾기는 원본에서 전혀 다른 모드라서 각각 따로 구현했다.
abstract class FindThingGame extends TimedMiniGame {
  FindThingGame._();

  factory FindThingGame.vehicle() = _VehicleFindGame;
  factory FindThingGame.animal() = _AnimalFindGame;
}

class _Vehicle {
  _Vehicle(this.layer, this.type, this.speed, this.color);

  /// 0 = 가장 가깝고 크고 빠름, 2 = 가장 멀고 작고 느림
  final int layer;
  int type;
  final double speed;
  final Color color;

  /// 원본 단위. x는 진행 방향(0 → 250), y는 도로 폭 방향(0 → 200)
  double x = 0, y = 0;
}

/// 위쪽 칸에 찾을 차 하나가 하얀 실루엣으로 나온다. 아래 도로에서는 색색의 차 실루엣들이
/// 원근(가까운 것은 크고 빠르게) 3겹으로 지나간다. 찾을 차와 같은 종류가 도로에 보이는 동안 정답.
class _VehicleFindGame extends FindThingGame {
  _VehicleFindGame() : super._();

  static const _kinds = [
    '🚗', // 0 승용차
    '🚛', // 1 트레일러 트럭
    '🚚', // 2 화물차
    '🚒', // 3 긴 트럭
    '🚐', // 4 승합차
    '🚌', // 5 버스
    '🚎', // 6 굴절 버스
    '🚙', // 7 트레일러 단 승용차
    '🏍️', // 8 오토바이
    '🚜', // 9 평판 트럭
    '🚓', // 10 트레일러 두 개 트럭
    '🚑', // 11 미니밴
  ];

  /// 난이도별로 나오는 종류 (원본 getRandomAvailableType)
  static const _easyKinds = [0, 2, 5, 8, 9];
  static const _normalKinds = [0, 1, 3, 4, 5, 8, 9];
  static const _allKinds = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];

  /// 겹별 크기 (원본 단위, 1 : 1/2 : 1/4)
  static const _layerSize = [56.0, 28.0, 14.0];
  static const _layers = 3;
  static const _roadLength = 250.0, _roadWidth = 200.0;

  /// 찾을 종류가 하나도 안 보인 채로 이만큼 지나면 다음에 들어오는 차를 그 종류로 (20초 안 보장)
  static const _forceAfter = 12.0;

  /// 원본 maxSpeed: 이동량 = 경과ms / maxSpeed × 속도 × (3 − 겹)
  double _maxSpeed = 30;
  int _perLayer = 4;
  List<int> _available = _easyKinds;

  final List<_Vehicle> _vehicles = [];
  int _targetType = 0;
  double _elapsed = 0;

  @override
  String get title => '탈것 찾기';
  @override
  String get hint => '보기와 같은 차가 보이면!';

  @override
  void init(Random rnd) {
    final d = _level(difficulty);
    _maxSpeed = const [30.0, 30.0, 40.0, 70.0][d];
    _perLayer = const [4, 6, 10, 15][d];
    _available = d == 0 ? _easyKinds : (d == 1 ? _normalKinds : _allKinds);
  }

  int _randomType(Random rnd) => pick(rnd, _available);

  @override
  void startRound(Random rnd) {
    _elapsed = 0;
    target = false;
    _targetType = _randomType(rnd);
    _vehicles.clear();
    // 먼 겹부터 넣어서 가까운 겹이 위에 그려지게 한다
    for (var layer = _layers - 1; layer >= 0; layer--) {
      for (var i = 0; i < _perLayer; i++) {
        var type = _randomType(rnd);
        while (type == _targetType) {
          type = _randomType(rnd);
        }
        final v = _Vehicle(
            layer, type, 1 + rnd.nextDouble() / 2, pick(rnd, shapeColors));
        _place(v, rnd, entering: false);
        _vehicles.add(v);
      }
    }
  }

  /// 원본 setCoords. 처음엔 도로 위 아무 데나, 다시 들어올 땐 시작점 바로 앞에.
  void _place(_Vehicle v, Random rnd, {required bool entering}) {
    final room = _roadWidth - _layerSize[v.layer];
    double randomX() => rnd.nextDouble() * (_roadLength - 100);
    var x = entering ? -_layerSize[0] + 5 : randomX();
    var y = rnd.nextDouble() * room;
    for (var tries = 0; tries < 100 && _tooClose(v, x, y); tries++) {
      if (!entering) x = randomX();
      y = rnd.nextDouble() * room;
    }
    v
      ..x = x
      ..y = y;
  }

  bool _tooClose(_Vehicle self, double x, double y) {
    for (final o in _vehicles) {
      if (identical(o, self) || o.layer != self.layer) continue;
      final dx = o.x - x, dy = o.y - y;
      if (dx * dx + dy * dy < 100) return true;
    }
    return false;
  }

  /// 원본 drawVehicle의 페이드: 시작점 근처에서 나타나고 끝 근처에서 사라진다.
  static int _alpha(double x) {
    if (x < 50) return ((x + 70) * 2).clamp(0, 255).toInt();
    if (x > _roadLength - 70) {
      return (255 - (x - (_roadLength - 70)) * 4).clamp(0, 255).toInt();
    }
    return 255;
  }

  @override
  void onTimer(Random rnd) {}

  @override
  void tick(double dt, Random rnd) {
    _elapsed += dt;
    // 원본은 20ms마다 setItems(false)를 불렀다 → 그 횟수
    final updates = (_elapsed / 0.02).floor();
    final step = dt * 1000 / _maxSpeed;
    var anyTargetType = _vehicles.any((v) => v.type == _targetType);

    for (final v in _vehicles) {
      v.x += step * v.speed * (3 - v.layer);
      if (v.x <= _roadLength - 10) continue;

      // 도로를 벗어난 차는 새 종류로 바꿔 시작점에 다시 넣는다.
      // 처음 2~4초 동안은 찾을 종류가 들어오지 않는다.
      var type = _randomType(rnd);
      while (type == _targetType && updates < 200 - rnd.nextInt(100)) {
        type = _randomType(rnd);
      }
      if (!anyTargetType && _elapsed >= _forceAfter) type = _targetType;
      if (type == _targetType) anyTargetType = true;
      v.type = type;
      _place(v, rnd, entering: true);
    }

    target = _vehicles.any((v) => v.type == _targetType && _visible(v));
  }

  /// 원본 조건(alpha > 10)에 더해, 차 앞부분이 도로 안에 들어와 있어야 한다.
  /// (원본은 도로 밖에 있어 안 보이는 작은 차도 정답으로 쳤는데, 보이지 않는 정답은 빼었다)
  bool _visible(_Vehicle v) =>
      _alpha(v.x) > 10 && v.x + _layerSize[v.layer] * 0.6 > 0;

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    final cx = size.width / 2;
    // 도로 폭 방향은 판이 좁으면 줄인다
    final lateral = min(s, (size.width - 8) / _roadWidth);
    // 보기 차는 판의 아래쪽 끝(화면 왼쪽)에 둔다. 위쪽 끝(화면 오른쪽) 가운데에는 일시정지 버튼이 있다.
    final road = Rect.fromLTRB(cx - _roadWidth / 2 * lateral, 4 * s,
        cx + _roadWidth / 2 * lateral, (4 + _roadLength) * s);

    // 찾을 차 (하얀 실루엣)
    final sample = Rect.fromCenter(
        center: Offset(cx, size.height - 35 * s), width: 62 * s, height: 52 * s);
    canvas.drawRRect(RRect.fromRectAndRadius(sample, Radius.circular(5 * s)),
        Paint()..color = AppColors.bg2);
    _paintEmoji(canvas, _kinds[_targetType], sample.center, 44 * s,
        angle: pi / 2, tint: Colors.white);

    // 도로
    canvas.drawRect(road, Paint()..color = AppColors.bg1);
    canvas.save();
    canvas.clipRect(road);
    for (final v in _vehicles) {
      final a = _alpha(v.x);
      if (a <= 0) continue;
      final e = _layerSize[v.layer];
      // 원본 x(진행 방향)는 판의 아래 → 위, y(도로 폭)는 판의 왼쪽 → 오른쪽
      final center = Offset(
        road.left + (v.y + e / 2) * lateral,
        road.bottom - (v.x + e / 2) * s,
      );
      _paintEmoji(canvas, _kinds[v.type], center, e * s,
          angle: pi / 2, tint: v.color.withAlpha(a));
    }
    canvas.restore();
    canvas.drawRect(
      road,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppColors.bg2,
    );
  }
}

// ───────────────────────── 실루엣 6칸 (SilFindAnimal / SilFindFlying / SilMadeByHumans) ─────────────────────────

class _Sil {
  const _Sil(this.emoji,
      {this.animal = false,
      this.flies = false,
      this.human = false,
      this.unclearMaker = false});
  final String emoji;
  final bool animal, flies, human;

  /// "사람이 만든 것" 모드에서는 헷갈려서 아예 내지 않는 것 (과일·하트·자물쇠 등)
  final bool unclearMaker;
}

/// 원본 실루엣 50종과 같은 구성 (동물 22, 그 밖 28)
const _silhouettes = [
  // 땅·물 동물
  _Sil('🐇', animal: true),
  _Sil('🐐', animal: true),
  _Sil('🐿️', animal: true),
  _Sil('🦘', animal: true),
  _Sil('🐪', animal: true),
  _Sil('🐫', animal: true),
  _Sil('🦌', animal: true),
  _Sil('🐘', animal: true),
  _Sil('🦓', animal: true),
  _Sil('🦂', animal: true),
  _Sil('🐍', animal: true),
  _Sil('🐁', animal: true),
  _Sil('🐖', animal: true),
  _Sil('🐒', animal: true),
  _Sil('🦏', animal: true),
  // 나는 동물
  _Sil('🦅', animal: true, flies: true),
  _Sil('🕊️', animal: true, flies: true),
  _Sil('🦇', animal: true, flies: true),
  _Sil('🐦', animal: true, flies: true),
  _Sil('🦆', animal: true, flies: true),
  _Sil('🦜', animal: true, flies: true),
  _Sil('🦉', animal: true, flies: true),
  // 자연
  _Sil('🌊'),
  _Sil('🌴'),
  // 사람이 만든 것
  _Sil('🍔', human: true),
  _Sil('🥫', human: true),
  _Sil('🚗', human: true),
  _Sil('🛵', human: true),
  _Sil('🚐', human: true),
  _Sil('🚲', human: true),
  _Sil('🚁', human: true, flies: true),
  _Sil('🏍️', human: true),
  _Sil('✈️', human: true, flies: true),
  // 사람이 만들었는지 애매한 것 (원본도 그 모드에서 뺐다)
  _Sil('🍎', human: true, unclearMaker: true),
  _Sil('🍌', human: true, unclearMaker: true),
  _Sil('🍑', human: true, unclearMaker: true),
  _Sil('🍅', human: true, unclearMaker: true),
  _Sil('🍒', human: true, unclearMaker: true),
  _Sil('🍐', human: true, unclearMaker: true),
  _Sil('❤️', human: true, unclearMaker: true),
  _Sil('🔒', human: true, unclearMaker: true),
  _Sil('☕', human: true, unclearMaker: true),
  _Sil('🍄', human: true, unclearMaker: true),
  _Sil('🚀', human: true, flies: true, unclearMaker: true),
  // 사람이 만든 것
  _Sil('🔔', human: true),
  _Sil('⚓', human: true),
  _Sil('✂️', human: true),
  _Sil('📎', human: true),
  // 자연
  _Sil('🍁'),
  _Sil('🌳'),
];

enum _SilKind {
  animal,
  fly,
  human;

  bool matches(_Sil s) => switch (this) {
        _SilKind.animal => s.animal,
        _SilKind.fly => s.flies,
        _SilKind.human => s.human,
      };

  bool inPool(_Sil s) => this != _SilKind.human || !s.unclearMaker;

  /// 칸을 바꿀 때 nextInt(50)이 이 값보다 크면 정답 실루엣.
  /// 판 초반에는 [oddsStart]에서 틱마다 1씩 내려가 [oddsFloor]에서 멈춘다.
  int get oddsStart => this == _SilKind.animal ? 60 : 55;
  int get oddsFloor => this == _SilKind.animal ? 40 : 42;

  /// 난이도별 칸 바뀌는 간격(ms)
  List<int> get delays => this == _SilKind.animal
      ? const [900, 500, 350, 200]
      : const [900, 600, 350, 200];

  Color get tint => switch (this) {
        _SilKind.animal => shapeColors[2],
        _SilKind.fly => shapeColors[1],
        _SilKind.human => shapeColors[3],
      };
}

/// 두 줄 3칸씩 6칸에 한 가지 색 실루엣이 천천히 돌고 있다.
/// 일정 간격마다 두 칸이 새 실루엣으로 바뀌고, 조건에 맞는 실루엣이 한 칸이라도 있으면 정답.
mixin _SilhouetteBoard on TimedMiniGame {
  _SilKind get _kind;

  static const _slots = 6;

  /// 이 시간이 지나도록 정답이 한 번도 안 나왔으면 다음 교체 때 억지로 낸다 (20초 안 보장)
  static const _forceAfter = 16.0;

  final List<int> _items = List.filled(_slots, 0);
  final List<double> _rot = List.filled(_slots, 0);
  final List<double> _rotSpeed = List.filled(_slots, 0);
  int _cursor = 0;
  int _ticks = 0;
  int _delay = 900;
  double _elapsed = 0;
  bool _hadTarget = false;

  int _pickSilhouette(Random rnd, bool wanted) {
    final pool = [
      for (var i = 0; i < _silhouettes.length; i++)
        if (_kind.inPool(_silhouettes[i]) &&
            _kind.matches(_silhouettes[i]) == wanted)
          i,
    ];
    return pick(rnd, pool);
  }

  /// 원본은 프레임마다 −1°~+1°씩 돌렸다
  double _randomSpin(Random rnd) => rnd.nextDouble() * 2 - 1;

  @override
  void init(Random rnd) {
    _delay = _kind.delays[_level(difficulty)];
  }

  @override
  void startRound(Random rnd) {
    for (var i = 0; i < _slots; i++) {
      _items[i] = _pickSilhouette(rnd, false);
      _rotSpeed[i] = _randomSpin(rnd);
    }
    _cursor = 2;
    _ticks = 0;
    _elapsed = 0;
    _hadTarget = false;
    target = false;
    timer(_delay, progress: true);
  }

  @override
  void onTimer(Random rnd) {
    final odds = max(_kind.oddsFloor, _kind.oddsStart - _ticks);
    for (var n = 0; n < 2; n++) {
      var wanted = rnd.nextInt(50) > odds;
      if (n == 0 && !_hadTarget && _elapsed >= _forceAfter) wanted = true;
      _items[_cursor] = _pickSilhouette(rnd, wanted);
      _rotSpeed[_cursor] = _randomSpin(rnd);
      final next = rnd.nextInt(_slots);
      _cursor = next != _cursor ? next : (_cursor + 1) % _slots;
    }
    _ticks++;
    target = _items.any((i) => _kind.matches(_silhouettes[i]));
    if (target) _hadTarget = true;
    timer(_delay, progress: true);
  }

  @override
  void tick(double dt, Random rnd) {
    _elapsed += dt;
    for (var i = 0; i < _slots; i++) {
      _rot[i] += _rotSpeed[i] * dt * 30;
    }
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = size.height / 320;
    final gap = 5 * s;
    final cell = min((size.width - gap - 12 * s) / 2, (260 * s - 2 * gap) / 3);
    final c = size.center(Offset.zero);
    final top = c.dy - (3 * cell + 2 * gap) / 2;
    final cellPaint = Paint()..color = AppColors.bg2;
    for (var i = 0; i < _slots; i++) {
      final col = i ~/ 3, row = i % 3;
      final left = col == 0 ? c.dx - gap / 2 - cell : c.dx + gap / 2;
      final rect = Rect.fromLTWH(left, top + row * (cell + gap), cell, cell);
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(5 * s)), cellPaint);
      _paintEmoji(
        canvas,
        _silhouettes[_items[i]].emoji,
        rect.center,
        (cell - 10 * s) * 0.8,
        angle: _rot[i] * pi / 180,
        tint: _kind.tint,
      );
    }
  }
}

/// 동물 찾기 (SilFindAnimal)
class _AnimalFindGame extends FindThingGame with _SilhouetteBoard {
  _AnimalFindGame() : super._();

  @override
  _SilKind get _kind => _SilKind.animal;
  @override
  String get title => '동물 찾기';
  @override
  String get hint => '동물이 보이면!';
}

/// 날 수 있나 (SilFindFlying) / 사람이 만든 것 (SilMadeByHumans)
class ThingQuestionGame extends TimedMiniGame with _SilhouetteBoard {
  ThingQuestionGame.canFly() : _kind = _SilKind.fly;
  ThingQuestionGame.madeByHuman() : _kind = _SilKind.human;

  @override
  final _SilKind _kind;

  @override
  String get title => _kind == _SilKind.fly ? '날 수 있나' : '사람이 만든 것';
  @override
  String get hint =>
      _kind == _SilKind.fly ? '날 수 있는 게 보이면!' : '사람이 만든 게 보이면!';
}
