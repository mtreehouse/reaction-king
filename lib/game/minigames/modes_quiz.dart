import 'dart:math';

import 'package:flutter/material.dart';

import 'minigame.dart';

// 글자·숫자·상식 계열 미니게임

const _muted = inkMuted;
const _accent = Color(0xFF1E63E9);

// ───────────────────────── 색깔 단어 (스트룹) ─────────────────────────

class StroopGame extends MiniGame {
  static const _colors = {
    '빨강': Color(0xFFE53935),
    '파랑': Color(0xFF1E63E9),
    '초록': Color(0xFF1FA84F),
    '노랑': Color(0xFFF2B705),
    '보라': Color(0xFF8E44AD),
    '주황': Color(0xFFF57C00),
  };

  bool _target = false;
  String _word = '빨강';
  Color _color = const Color(0xFFE53935);

  @override
  String get title => '색깔 단어';
  @override
  String get hint => '글자 색과 단어가 같을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final names = _colors.keys.toList();
    _word = pick(rnd, names);
    final colorName =
        wantTarget ? _word : pick(rnd, names.where((n) => n != _word).toList());
    _color = _colors[colorName]!;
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

// ───────────────────────── 초성 퀴즈 ─────────────────────────

class ChoseongGame extends MiniGame {
  static const _cho = [
    'ㄱ', 'ㄲ', 'ㄴ', 'ㄷ', 'ㄸ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅃ', 'ㅅ', //
    'ㅆ', 'ㅇ', 'ㅈ', 'ㅉ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
  ];
  static const plain = [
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
    _word = pick(rnd, _words);
    final real = choseong(_word);
    if (wantTarget) {
      _shown = real;
    } else {
      final chars = real.split('');
      final i = rnd.nextInt(chars.length);
      chars[i] = pick(rnd, plain.where((c) => c != chars[i]).toList());
      _shown = chars.join();
    }
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final c = size.center(Offset.zero);
    drawText(canvas, _shown, c - Offset(0, s * 0.18),
        size: s * 0.2, color: _accent, weight: FontWeight.w900);
    drawText(canvas, _word, c + Offset(0, s * 0.16), size: s * 0.17);
  }
}

// ───────────────────────── 맞춤법 ─────────────────────────

class SpellingGame extends MiniGame {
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
    final p = pick(rnd, _pairs);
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

// ───────────────────────── 수도 퀴즈 ─────────────────────────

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
    final d = pick(rnd, _data);
    _country = d.$1;
    _city = wantTarget ? d.$2 : d.$3;
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final c = size.center(Offset.zero);
    drawText(canvas, _country, c - Offset(0, s * 0.17),
        size: s * 0.14, color: _muted);
    drawText(canvas, _city, c + Offset(0, s * 0.12),
        size: s * 0.17, maxWidth: size.width * 0.95);
  }
}

// ───────────────────────── 국기 ─────────────────────────

class FlagGame extends MiniGame {
  static const _names = {
    'KR': '대한민국', 'JP': '일본', 'CN': '중국', 'US': '미국', 'GB': '영국',
    'FR': '프랑스', 'DE': '독일', 'IT': '이탈리아', 'ES': '스페인',
    'CA': '캐나다', 'BR': '브라질', 'AU': '호주', 'IN': '인도', 'RU': '러시아',
    'MX': '멕시코', 'SE': '스웨덴', 'NO': '노르웨이', 'FI': '핀란드',
    'NL': '네덜란드', 'BE': '벨기에', 'CH': '스위스', 'TR': '튀르키예',
    'VN': '베트남', 'TH': '태국', 'AR': '아르헨티나', 'EG': '이집트',
    'GR': '그리스', 'PT': '포르투갈', 'IE': '아일랜드', 'NZ': '뉴질랜드',
    'ID': '인도네시아', 'PL': '폴란드', 'AT': '오스트리아',
  };

  // 서로 헷갈리는 국기 묶음
  static const _similar = [
    ['NL', 'RU', 'FR'],
    ['IT', 'IE', 'MX'],
    ['SE', 'FI', 'NO'],
    ['AU', 'NZ', 'GB'],
    ['BE', 'DE'],
    ['ID', 'PL', 'AT'],
  ];

  static String flagEmoji(String code) =>
      String.fromCharCodes(code.codeUnits.map((c) => 0x1F1E6 + c - 65));

  bool _target = false;
  String _code = 'KR';
  String _name = '대한민국';

  @override
  String get title => '국기';
  @override
  String get hint => '국기와 나라 이름이 맞을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final codes = _names.keys.toList();
    _code = pick(rnd, codes);
    if (wantTarget) {
      _name = _names[_code]!;
    } else {
      final group = _similar.where((g) => g.contains(_code)).toList();
      final pool = (group.isNotEmpty && rnd.nextDouble() < 0.7)
          ? group.first.where((c) => c != _code).toList()
          : codes.where((c) => c != _code).toList();
      _name = _names[pick(rnd, pool)]!;
    }
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final c = size.center(Offset.zero);
    drawText(canvas, flagEmoji(_code), c - Offset(0, s * 0.14), size: s * 0.36);
    drawText(canvas, _name, c + Offset(0, s * 0.3), size: s * 0.13);
  }
}

// ───────────────────────── 순서 (ABC / ㄱㄴㄷ) ─────────────────────────

class OrderGame extends MiniGame {
  static final _abc =
      List.generate(26, (i) => String.fromCharCode(65 + i));

  bool _target = false;
  List<String> _letters = [];

  @override
  String get title => 'ABC · ㄱㄴㄷ';
  @override
  String get hint => '순서대로일 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final source = rnd.nextBool() ? _abc : ChoseongGame.plain;
    final idx = <int>{};
    final count = 3 + difficulty;
    while (idx.length < count) {
      idx.add(rnd.nextInt(source.length));
    }
    final sorted = idx.toList()..sort();
    _letters = sorted.map((i) => source[i]).toList();
    if (!wantTarget) {
      final i = rnd.nextInt(_letters.length - 1);
      final t = _letters[i];
      _letters[i] = _letters[i + 1];
      _letters[i + 1] = t;
    }
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    drawText(canvas, _letters.join('  '), size.center(Offset.zero),
        size: min(s * 0.22, size.width / (_letters.length * 2.2)),
        weight: FontWeight.w900);
  }
}

// ───────────────────────── 식이 맞나 ─────────────────────────

class EquationGame extends MiniGame {
  static const _primes = [
    2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71,
  ];
  static const _fakePrimes = [9, 15, 21, 25, 27, 33, 35, 39, 49, 51, 57, 63, 69];

  bool _target = false;
  String _text = '';

  @override
  String get title => '계산';
  @override
  String get hint => '식이 맞을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    if (rnd.nextDouble() < 0.2) {
      final n = wantTarget ? pick(rnd, _primes) : pick(rnd, _fakePrimes);
      _text = '$n = 소수';
    } else {
      final op = rnd.nextInt(3);
      final range = op == 2 ? [6, 9, 12, 19][difficulty] : [15, 40, 90, 400][difficulty];
      final a = 2 + rnd.nextInt(range);
      final b = 2 + rnd.nextInt(range);
      final (sym, result) = switch (op) {
        0 => ('+', a + b),
        1 => ('−', max(a, b) - min(a, b)),
        _ => ('×', a * b),
      };
      final left = op == 1 ? '${max(a, b)} $sym ${min(a, b)}' : '$a $sym $b';
      var shown = result;
      if (!wantTarget) {
        final off = 1 + rnd.nextInt(op == 2 ? 4 : 2);
        shown = rnd.nextBool() || result - off < 0 ? result + off : result - off;
      }
      _text = '$left = $shown';
    }
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    drawText(canvas, _text, size.center(Offset.zero),
        size: min(size.width / 7, size.height * 0.3),
        weight: FontWeight.w900,
        maxWidth: size.width);
  }
}

// ───────────────────────── 나라 비교 (면적·인구) ─────────────────────────

class CountryCompareGame extends MiniGame {
  CountryCompareGame.area()
      : _title = '더 넓은 나라',
        _hint = '왼쪽 나라가 더 넓을 때!',
        _unit = '면적',
        _data = _area;

  CountryCompareGame.population()
      : _title = '인구 많은 나라',
        _hint = '왼쪽 나라 인구가 더 많을 때!',
        _unit = '인구',
        _data = _population;

  // 면적 (만 km², 근사치)
  static const _area = {
    '러시아': 1710, '캐나다': 998, '미국': 983, '중국': 960, '브라질': 852,
    '호주': 769, '인도': 329, '아르헨티나': 278, '카자흐스탄': 272,
    '알제리': 238, '멕시코': 196, '몽골': 156, '이집트': 100, '프랑스': 55,
    '스페인': 51, '스웨덴': 45, '일본': 38, '독일': 36, '베트남': 33,
    '이탈리아': 30, '영국': 24, '대한민국': 10, '포르투갈': 9.2, '스위스': 4.1,
  };

  // 인구 (백만 명, 2024년 무렵 근사치)
  static const _population = {
    '인도': 1440, '중국': 1410, '미국': 340, '인도네시아': 280, '브라질': 212,
    '나이지리아': 225, '러시아': 144, '멕시코': 130, '일본': 124, '필리핀': 115,
    '이집트': 113, '베트남': 100, '독일': 84, '영국': 69, '프랑스': 68,
    '이탈리아': 59, '대한민국': 52, '스페인': 48, '캐나다': 41, '호주': 27,
    '네덜란드': 18, '스웨덴': 10.5, '뉴질랜드': 5.2, '몽골': 3.5,
  };

  final String _title, _hint, _unit;
  final Map<String, num> _data;

  bool _target = false;
  String _left = '', _right = '';

  @override
  String get title => _title;
  @override
  String get hint => _hint;
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final names = _data.keys.toList();
    while (true) {
      final a = pick(rnd, names), b = pick(rnd, names);
      final va = _data[a]!, vb = _data[b]!;
      if (a == b) continue;
      // 난이도가 낮을수록 차이가 큰 쌍만
      final minRatio = [1.6, 1.3, 1.15, 1.05][difficulty];
      if (max(va, vb) / min(va, vb) < minRatio) continue;
      final big = va > vb ? a : b, small = va > vb ? b : a;
      _left = wantTarget ? big : small;
      _right = wantTarget ? small : big;
      break;
    }
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final c = size.center(Offset.zero);
    drawText(canvas, _unit, c - Offset(0, s * 0.28),
        size: s * 0.09, color: _muted);
    final fs = min(s * 0.14, size.width / 12);
    drawText(canvas, _left, c - Offset(size.width * 0.25, 0),
        size: fs, maxWidth: size.width * 0.45);
    drawText(canvas, 'vs', c, size: fs * 0.7, color: _muted);
    drawText(canvas, _right, c + Offset(size.width * 0.25, 0),
        size: fs, maxWidth: size.width * 0.45);
  }
}
