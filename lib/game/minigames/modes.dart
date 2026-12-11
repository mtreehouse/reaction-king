import 'dart:math';

import 'package:flutter/material.dart';

import 'minigame.dart';

/// 메뉴에서 선택할 수 있는 모드 목록. 새 모드는 여기에 추가.
class ModeInfo {
  ModeInfo(this.id, this.name, this.create);
  final String id;
  final String name;
  final MiniGame Function() create;
}

final List<ModeInfo> allModes = [
  ModeInfo('stroop', '색깔 단어', StroopGame.new),
  ModeInfo('choseong', '초성 퀴즈', ChoseongGame.new),
  ModeInfo('spelling', '맞춤법', SpellingGame.new),
  ModeInfo('capital', '수도 퀴즈', CapitalGame.new),
  ModeInfo('pair', '같은 모양', PairShapesGame.new),
  ModeInfo('plusminus', '+ vs −', PlusMinusGame.new),
  ModeInfo('circle', '원 찾기', FindCircleGame.new),
];

T _pick<T>(Random rnd, List<T> list) => list[rnd.nextInt(list.length)];

// ───────────────────────── 1. 색깔 단어 (스트룹) ─────────────────────────

class StroopGame extends MiniGame {
  static const _colors = {
    '빨강': Color(0xFFFF4D4D),
    '파랑': Color(0xFF4D8CFF),
    '초록': Color(0xFF4DFF88),
    '노랑': Color(0xFFFFE14D),
    '보라': Color(0xFFB36BFF),
    '주황': Color(0xFFFF9A3D),
  };

  bool _target = false;
  String _word = '빨강';
  Color _color = const Color(0xFFFF4D4D);

  @override
  String get title => '색깔 단어';
  @override
  String get hint => '글자 색과 단어가 같을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final names = _colors.keys.toList();
    _word = _pick(rnd, names);
    if (wantTarget) {
      _color = _colors[_word]!;
    } else {
      final others = names.where((n) => n != _word).toList();
      _color = _colors[_pick(rnd, others)]!;
    }
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    drawText(canvas, _word, size.center(Offset.zero),
        size: min(size.width, size.height) * 0.34,
        color: _color,
        weight: FontWeight.w900);
  }
}

// ───────────────────────── 2. 초성 퀴즈 ─────────────────────────

class ChoseongGame extends MiniGame {
  static const _cho = [
    'ㄱ', 'ㄲ', 'ㄴ', 'ㄷ', 'ㄸ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅃ', 'ㅅ', //
    'ㅆ', 'ㅇ', 'ㅈ', 'ㅉ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
  ];
  static const _plain = [
    'ㄱ', 'ㄴ', 'ㄷ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅅ', 'ㅇ', 'ㅈ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
  ];
  static const _words = [
    '사과', '바나나', '김치', '비빔밥', '떡볶이', '호랑이', '고양이', '강아지',
    '컴퓨터', '자동차', '비행기', '냉장고', '무지개', '눈사람', '해바라기',
    '수박', '라면', '지하철', '도서관', '운동장', '피아노', '불고기',
  ];

  static String choseong(String word) => word.runes.map((c) {
        if (c >= 0xAC00 && c <= 0xD7A3) return _cho[(c - 0xAC00) ~/ 588];
        return String.fromCharCode(c);
      }).join();

  bool _target = false;
  String _word = '사과';
  String _shown = 'ㅅㄱ';

  @override
  String get title => '초성 퀴즈';
  @override
  String get hint => '초성과 단어가 맞을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _word = _pick(rnd, _words);
    final real = choseong(_word);
    if (wantTarget) {
      _shown = real;
    } else {
      // 한 글자만 살짝 바꿔서 헷갈리게
      final chars = real.split('');
      final i = rnd.nextInt(chars.length);
      final others = _plain.where((c) => c != chars[i]).toList();
      chars[i] = _pick(rnd, others);
      _shown = chars.join();
    }
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final c = size.center(Offset.zero);
    drawText(canvas, _shown, c - Offset(0, s * 0.18),
        size: s * 0.2, color: const Color(0xFFFFD25C), weight: FontWeight.w900);
    drawText(canvas, _word, c + Offset(0, s * 0.16), size: s * 0.17);
  }
}

// ───────────────────────── 3. 맞춤법 ─────────────────────────

class SpellingGame extends MiniGame {
  // (맞는 표기, 틀린 표기)
  static const _pairs = [
    ('설거지', '설겆이'),
    ('어떡해', '어떻해'),
    ('며칠', '몇일'),
    ('금세', '금새'),
    ('오랜만에', '오랫만에'),
    ('깨끗이', '깨끗히'),
    ('희한하다', '희안하다'),
    ('일부러', '일부로'),
    ('왠지', '웬지'),
    ('웬일', '왠일'),
    ('굳이', '구지'),
    ('역할', '역활'),
    ('어이없다', '어의없다'),
    ('되뇌다', '되뇌이다'),
    ('얽히고설키다', '얼키고설키다'),
    ('삼가다', '삼가하다'),
  ];

  bool _target = false;
  String _word = '설거지';

  @override
  String get title => '맞춤법';
  @override
  String get hint => '맞춤법이 맞을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final p = _pick(rnd, _pairs);
    _word = wantTarget ? p.$1 : p.$2;
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    drawText(canvas, _word, size.center(Offset.zero),
        size: min(size.width / (_word.length + 1), size.height * 0.3),
        maxWidth: size.width);
  }
}

// ───────────────────────── 4. 수도 퀴즈 ─────────────────────────

class CapitalGame extends MiniGame {
  // (나라, 수도, 헷갈리는 오답)
  static const _data = [
    ('호주', '캔버라', '시드니'),
    ('캐나다', '오타와', '토론토'),
    ('브라질', '브라질리아', '상파울루'),
    ('튀르키예', '앙카라', '이스탄불'),
    ('스위스', '베른', '취리히'),
    ('베트남', '하노이', '호찌민'),
    ('뉴질랜드', '웰링턴', '오클랜드'),
    ('인도', '뉴델리', '뭄바이'),
    ('미국', '워싱턴 D.C.', '뉴욕'),
    ('중국', '베이징', '상하이'),
    ('일본', '도쿄', '오사카'),
    ('스페인', '마드리드', '바르셀로나'),
    ('이탈리아', '로마', '밀라노'),
    ('독일', '베를린', '뮌헨'),
    ('모로코', '라바트', '카사블랑카'),
    ('필리핀', '마닐라', '세부'),
  ];

  bool _target = false;
  String _country = '호주';
  String _city = '캔버라';

  @override
  String get title => '수도 퀴즈';
  @override
  String get hint => '수도가 맞을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final d = _pick(rnd, _data);
    _country = d.$1;
    _city = wantTarget ? d.$2 : d.$3;
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final c = size.center(Offset.zero);
    drawText(canvas, _country, c - Offset(0, s * 0.17),
        size: s * 0.14, color: const Color(0xFFB9B2E6));
    drawText(canvas, _city, c + Offset(0, s * 0.12),
        size: s * 0.17, maxWidth: size.width * 0.95);
  }
}

// ───────────────────────── 5. 같은 모양 ─────────────────────────

class PairShapesGame extends MiniGame {
  bool _target = false;
  List<(ShapeType, int)> _items = [];

  @override
  String get title => '같은 모양';
  @override
  String get hint => '모양·색이 똑같은 2개가 있을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final all = <(ShapeType, int)>[
      for (final t in ShapeType.values)
        for (var c = 0; c < shapeColors.length; c++) (t, c),
    ]..shuffle(rnd);
    if (wantTarget) {
      _items = [all[0], all[1], all[2], all[0]]..shuffle(rnd);
    } else {
      _items = all.take(4).toList();
    }
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final r = min(size.width / 4, size.height / 2) * 0.32;
    for (var i = 0; i < _items.length; i++) {
      final x = size.width * (i + 0.5) / _items.length;
      drawShape(canvas, _items[i].$1, Offset(x, size.height / 2), r,
          shapeColors[_items[i].$2]);
    }
  }
}

// ───────────────────────── 6. + vs − ─────────────────────────

class PlusMinusGame extends MiniGame {
  bool _target = false;
  List<(Offset, bool)> _signs = [];

  @override
  String get title => '+ vs −';
  @override
  String get hint => '+가 −보다 많을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final total = 9 + rnd.nextInt(4) * 2; // 홀수 → 동점 없음
    final diff = 1 + rnd.nextInt(2) * 2; // 1 또는 3 차이
    final more = (total + diff) ~/ 2;
    final plus = wantTarget ? more : total - more;
    final cells = randomCells(rnd, 6, 3, total);
    _signs = [
      for (var i = 0; i < total; i++) (cells[i], i < plus),
    ];
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final fs = min(size.width / 6, size.height / 3) * 0.7;
    for (final (pos, isPlus) in _signs) {
      drawText(canvas, isPlus ? '+' : '−',
          Offset(pos.dx * size.width, pos.dy * size.height),
          size: fs,
          color: isPlus ? const Color(0xFF8CFF7A) : const Color(0xFFFF5C8A),
          weight: FontWeight.w900);
    }
  }
}

// ───────────────────────── 7. 원 찾기 ─────────────────────────

class FindCircleGame extends MiniGame {
  bool _target = false;
  List<(Offset, ShapeType, int)> _shapes = [];

  @override
  String get title => '원 찾기';
  @override
  String get hint => '동그라미가 보이면!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final n = 6 + rnd.nextInt(4);
    final cells = randomCells(rnd, 5, 3, n);
    const others = [ShapeType.square, ShapeType.triangle, ShapeType.diamond];
    _shapes = [
      for (var i = 0; i < n; i++)
        (
          cells[i],
          (wantTarget && i == 0) ? ShapeType.circle : _pick(rnd, others),
          rnd.nextInt(shapeColors.length),
        ),
    ];
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final r = min(size.width / 5, size.height / 3) * 0.3;
    for (final (pos, type, color) in _shapes) {
      drawShape(canvas, type, Offset(pos.dx * size.width, pos.dy * size.height),
          r, shapeColors[color]);
    }
  }
}
