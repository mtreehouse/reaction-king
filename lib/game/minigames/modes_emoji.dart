import 'dart:math';

import 'package:flutter/material.dart';

import 'minigame.dart';

// 이모지(동물·사물·탈것) 계열 미니게임

class Thing {
  const Thing(this.emoji, this.name,
      {this.animal = false,
      this.flies = false,
      this.human = false,
      this.vehicle = false});
  final String emoji, name;
  final bool animal, flies, human, vehicle;
}

// 헷갈리는 것(닭, 풍선 등)은 일부러 뺐다
const things = [
  // 동물
  Thing('🐦', '새', animal: true, flies: true),
  Thing('🦅', '독수리', animal: true, flies: true),
  Thing('🦋', '나비', animal: true, flies: true),
  Thing('🐝', '벌', animal: true, flies: true),
  Thing('🦇', '박쥐', animal: true, flies: true),
  Thing('🦉', '부엉이', animal: true, flies: true),
  Thing('🐧', '펭귄', animal: true),
  Thing('🐘', '코끼리', animal: true),
  Thing('🐶', '강아지', animal: true),
  Thing('🐱', '고양이', animal: true),
  Thing('🐟', '물고기', animal: true),
  Thing('🐢', '거북이', animal: true),
  Thing('🐍', '뱀', animal: true),
  Thing('🦒', '기린', animal: true),
  Thing('🐰', '토끼', animal: true),
  Thing('🐌', '달팽이', animal: true),
  // 사람이 만든 것
  Thing('✈️', '비행기', human: true, flies: true, vehicle: true),
  Thing('🚁', '헬리콥터', human: true, flies: true, vehicle: true),
  Thing('🚀', '로켓', human: true, flies: true, vehicle: true),
  Thing('🚗', '자동차', human: true, vehicle: true),
  Thing('🚲', '자전거', human: true, vehicle: true),
  Thing('🚌', '버스', human: true, vehicle: true),
  Thing('🚂', '기차', human: true, vehicle: true),
  Thing('⛵', '돛단배', human: true, vehicle: true),
  Thing('🚜', '트랙터', human: true, vehicle: true),
  Thing('🏠', '집', human: true),
  Thing('⌚', '시계', human: true),
  Thing('📱', '휴대폰', human: true),
  Thing('✂️', '가위', human: true),
  Thing('🔨', '망치', human: true),
  Thing('💡', '전구', human: true),
  Thing('🎸', '기타', human: true),
  Thing('👟', '운동화', human: true),
  Thing('☂️', '우산', human: true),
  // 자연
  Thing('🌳', '나무'),
  Thing('🌸', '꽃'),
  Thing('🌵', '선인장'),
  Thing('🍎', '사과'),
  Thing('🍄', '버섯'),
  Thing('🌙', '달'),
  Thing('⛰️', '산'),
  Thing('🌊', '파도'),
  Thing('☁️', '구름'),
  Thing('🍌', '바나나'),
];

/// 물건 하나를 보여주고 조건에 맞으면 누르는 모드 (날 수 있나 / 사람이 만들었나)
class ThingQuestionGame extends MiniGame {
  ThingQuestionGame.canFly()
      : _title = '날 수 있나',
        _hint = '날 수 있는 것일 때!',
        _test = ((t) => t.flies);

  ThingQuestionGame.madeByHuman()
      : _title = '사람이 만든 것',
        _hint = '사람이 만든 것일 때!',
        _test = ((t) => t.human);

  final String _title, _hint;
  final bool Function(Thing) _test;

  bool _target = false;
  Thing _thing = things.first;

  @override
  String get title => _title;
  @override
  String get hint => _hint;
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _thing = pick(rnd, things.where((t) => _test(t) == wantTarget).toList());
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final c = size.center(Offset.zero);
    drawEmoji(canvas, _thing.emoji, c - Offset(0, s * 0.1), s * 0.42);
    drawText(canvas, _thing.name, c + Offset(0, s * 0.36),
        size: s * 0.1, color: inkMuted);
  }
}

/// 여러 이모지 사이에서 특정 종류를 찾는 모드 (탈것 / 동물)
class FindThingGame extends MiniGame {
  FindThingGame.vehicle()
      : _title = '탈것 찾기',
        _hint = '탈것이 보이면!',
        _test = ((t) => t.vehicle);

  FindThingGame.animal()
      : _title = '동물 찾기',
        _hint = '동물이 보이면!',
        _test = ((t) => t.animal);

  final String _title, _hint;
  final bool Function(Thing) _test;

  bool _target = false;
  List<(Offset, Thing)> _items = [];

  @override
  String get title => _title;
  @override
  String get hint => _hint;
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final yes = things.where(_test).toList();
    final no = things.where((t) => !_test(t)).toList()..shuffle(rnd);
    final n = 4 + difficulty * 2 + rnd.nextInt(3);
    final cells = randomCells(rnd, 5, 3, n);
    _items = [
      for (var i = 0; i < n; i++)
        (cells[i], (wantTarget && i == 0) ? pick(rnd, yes) : no[i % no.length]),
    ];
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final fs = min(size.width / 5, size.height / 3) * 0.55;
    for (final (pos, thing) in _items) {
      drawEmoji(canvas, thing.emoji,
          Offset(pos.dx * size.width, pos.dy * size.height), fs);
    }
  }
}

// ───────────────────────── 판다? ─────────────────────────

class PandaGame extends MiniGame {
  static const _lookAlikes = ['🐻', '🐨', '🐻‍❄️', '🦝', '🐮', '🐶', '🐱', '🐹'];

  bool _target = false;
  String _emoji = '🐼';

  @override
  String get title => '판다?';
  @override
  String get hint => '판다일 때!';
  @override
  bool get isTarget => _target;
  @override
  bool get isShort => true;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _emoji = wantTarget ? '🐼' : pick(rnd, _lookAlikes);
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    drawEmoji(canvas, _emoji, size.center(Offset.zero),
        min(size.width, size.height) * 0.55,
        silhouette: false);
  }
}
