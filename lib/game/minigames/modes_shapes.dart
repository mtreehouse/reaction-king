import 'dart:math';

import 'package:flutter/material.dart';

import 'minigame.dart';

// 도형·기호·보드 계열 미니게임

typedef _Combo = (ShapeType, int); // (모양, 색 번호)

List<_Combo> _allCombos(Random rnd) => [
      for (final t in ShapeType.values)
        for (var c = 0; c < shapeColors.length; c++) (t, c),
    ]..shuffle(rnd);

void _drawRow(Canvas canvas, Size size, List<_Combo> items, {int rows = 1}) {
  final cols = (items.length / rows).ceil();
  final r = min(size.width / cols, size.height / rows) * 0.32;
  for (var i = 0; i < items.length; i++) {
    final cx = size.width * ((i % cols) + 0.5) / cols;
    final cy = size.height * ((i ~/ cols) + 0.5) / rows;
    drawShape(canvas, items[i].$1, Offset(cx, cy), r, shapeColors[items[i].$2]);
  }
}

// ───────────────────────── 같은 모양 2개 ─────────────────────────

class PairShapesGame extends MiniGame {
  bool _target = false;
  List<_Combo> _items = [];

  @override
  String get title => '같은 모양 2개';
  @override
  String get hint => '모양·색이 똑같은 2개가 있을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final all = _allCombos(rnd);
    _items = wantTarget
        ? ([all[0], all[1], all[2], all[0]]..shuffle(rnd))
        : all.take(4).toList();
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) => _drawRow(canvas, size, _items);
}

// ───────────────────────── 같은 모양 3개 ─────────────────────────

class ThreeSameGame extends MiniGame {
  bool _target = false;
  List<_Combo> _items = [];

  @override
  String get title => '같은 모양 3개';
  @override
  String get hint => '모양·색이 똑같은 3개가 있을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final all = _allCombos(rnd);
    _items = wantTarget
        ? [all[0], all[0], all[0], all[1], all[2], all[3]]
        : [all[0], all[0], all[1], all[1], all[2], all[3]]; // 2개짜리 함정
    _items.shuffle(rnd);
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) =>
      _drawRow(canvas, size, _items, rows: 2);
}

// ───────────────────────── 서로 다른 5개 ─────────────────────────

class FiveDifferentGame extends MiniGame {
  bool _target = false;
  List<_Combo> _items = [];

  @override
  String get title => '다 다른 모양';
  @override
  String get hint => '5개 모양이 전부 다를 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final types = [...ShapeType.values]..shuffle(rnd);
    final chosen = types.take(5).toList();
    if (!wantTarget) chosen[4] = chosen[rnd.nextInt(4)];
    chosen.shuffle(rnd);
    _items = [for (final t in chosen) (t, rnd.nextInt(shapeColors.length))];
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) => _drawRow(canvas, size, _items);
}

// ───────────────────────── + vs − ─────────────────────────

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
    final total = 7 + difficulty * 2 + rnd.nextInt(2) * 2; // 홀수 → 동점 없음
    final diff = switch (difficulty) {
      0 => 3 + rnd.nextInt(2) * 2, // 3 또는 5 차이
      3 => 1,
      _ => 1 + rnd.nextInt(2) * 2, // 1 또는 3 차이
    };
    final more = (total + diff) ~/ 2;
    final plus = wantTarget ? more : total - more;
    final cells = randomCells(rnd, 6, 3, total);
    _signs = [for (var i = 0; i < total; i++) (cells[i], i < plus)];
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final fs = min(size.width / 6, size.height / 3) * 0.7;
    for (final (pos, isPlus) in _signs) {
      drawText(canvas, isPlus ? '+' : '−',
          Offset(pos.dx * size.width, pos.dy * size.height),
          size: fs,
          color: isPlus ? const Color(0xFF2EAD4B) : const Color(0xFFE53950),
          weight: FontWeight.w900);
    }
  }
}

// ───────────────────────── 원 찾기 ─────────────────────────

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
  bool get isShort => true;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final n = 4 + difficulty * 2 + rnd.nextInt(3);
    final cells = randomCells(rnd, 5, 3, n);
    final others =
        ShapeType.values.where((t) => t != ShapeType.circle).toList();
    _shapes = [
      for (var i = 0; i < n; i++)
        (
          cells[i],
          (wantTarget && i == 0) ? ShapeType.circle : pick(rnd, others),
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

// ───────────────────────── 개수 세기 ─────────────────────────

class CountShapesGame extends MiniGame {
  bool _target = false;
  ShapeType _type = ShapeType.triangle;
  int _claim = 0;
  List<(Offset, ShapeType, int)> _shapes = [];

  @override
  String get title => '개수 세기';
  @override
  String get hint => '도형 개수가 맞을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _type = pick(rnd, ShapeType.values);
    final n = 2 + difficulty + rnd.nextInt(5);
    final distractors = 1 + rnd.nextInt(3 + difficulty);
    final others = ShapeType.values.where((t) => t != _type).toList();
    final cells = randomCells(rnd, 6, 3, n + distractors);
    _shapes = [
      for (var i = 0; i < n + distractors; i++)
        (cells[i], i < n ? _type : pick(rnd, others), rnd.nextInt(4)),
    ];
    _claim = wantTarget ? n : (rnd.nextBool() || n <= 2 ? n + 1 : n - 1);
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    const top = 0.22;
    final labelY = size.height * top / 2;
    final lr = size.height * 0.07;
    drawShape(canvas, _type, Offset(size.width / 2 - lr * 1.6, labelY), lr,
        ink);
    drawText(canvas, '× $_claim', Offset(size.width / 2 + lr * 1.2, labelY),
        size: lr * 2);
    final area = Size(size.width, size.height * (1 - top));
    final r = min(area.width / 6, area.height / 3) * 0.3;
    for (final (pos, type, color) in _shapes) {
      drawShape(
          canvas,
          type,
          Offset(pos.dx * area.width, size.height * top + pos.dy * area.height),
          r,
          shapeColors[color]);
    }
  }
}

// ───────────────────────── 주사위 ─────────────────────────

class DiceGame extends MiniGame {
  bool _target = false;
  List<int> _red = [1, 1], _blue = [1, 1];

  @override
  String get title => '주사위';
  @override
  String get hint => '빨강 합 = 파랑 합일 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _red = [1 + rnd.nextInt(6), 1 + rnd.nextInt(6)];
    final sum = _red[0] + _red[1];
    while (true) {
      _blue = [1 + rnd.nextInt(6), 1 + rnd.nextInt(6)];
      if ((_blue[0] + _blue[1] == sum) == wantTarget) break;
    }
    _target = wantTarget;
  }

  void _die(Canvas canvas, Offset c, double s, int v, Color color) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: s, height: s),
            Radius.circular(s * 0.18)),
        Paint()..color = color);
    const pos = {
      1: [(0, 0)],
      2: [(-1, -1), (1, 1)],
      3: [(-1, -1), (0, 0), (1, 1)],
      4: [(-1, -1), (1, -1), (-1, 1), (1, 1)],
      5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)],
      6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)],
    };
    for (final (x, y) in pos[v]!) {
      canvas.drawCircle(c + Offset(x * s * 0.26, y * s * 0.26), s * 0.09,
          Paint()..color = Colors.white);
    }
  }

  @override
  void render(Canvas canvas, Size size) {
    final s = min(size.width / 5.5, size.height * 0.5);
    final cy = size.height / 2;
    const red = Color(0xFFE5384F), blue = Color(0xFF3A7BEB);
    final xs = [0.14, 0.34, 0.66, 0.86].map((f) => f * size.width).toList();
    _die(canvas, Offset(xs[0], cy), s, _red[0], red);
    _die(canvas, Offset(xs[1], cy), s, _red[1], red);
    _die(canvas, Offset(xs[2], cy), s, _blue[0], blue);
    _die(canvas, Offset(xs[3], cy), s, _blue[1], blue);
  }
}

// ───────────────────────── 슬픈 얼굴 ─────────────────────────

class SadFaceGame extends MiniGame {
  bool _target = false;
  List<(Offset, bool)> _faces = []; // (위치, 슬픈가)

  @override
  String get title => '슬픈 얼굴';
  @override
  String get hint => '슬픈 얼굴이 있을 때!';
  @override
  bool get isTarget => _target;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    final n = 5 + difficulty * 2 + rnd.nextInt(3);
    final cells = randomCells(rnd, 6, 3, n);
    _faces = [for (var i = 0; i < n; i++) (cells[i], wantTarget && i == 0)];
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final r = min(size.width / 6, size.height / 3) * 0.36;
    final stroke = Paint()
      ..color = const Color(0xFF3B2A00)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.12
      ..strokeCap = StrokeCap.round;
    for (final (pos, sad) in _faces) {
      final c = Offset(pos.dx * size.width, pos.dy * size.height);
      canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFD84D));
      final eye = Paint()..color = const Color(0xFF3B2A00);
      canvas.drawCircle(c + Offset(-r * 0.35, -r * 0.25), r * 0.11, eye);
      canvas.drawCircle(c + Offset(r * 0.35, -r * 0.25), r * 0.11, eye);
      final mouth = Rect.fromCenter(
          center: c + Offset(0, sad ? r * 0.55 : r * 0.05),
          width: r * 1.0,
          height: r * 0.7);
      canvas.drawArc(mouth, sad ? pi * 1.15 : pi * 0.15, pi * 0.7, false, stroke);
    }
  }
}

// ───────────────────────── 흰색 ─────────────────────────

class WhiteGame extends MiniGame {
  // 난이도가 높을수록 흰색에 더 가까운 색
  static const _nearWhite = [
    [Color(0xFFFFE08A), Color(0xFFBFD8FF), Color(0xFFFFC2D1), Color(0xFFC8F5C0)],
    [Color(0xFFFFF0C4), Color(0xFFE0ECFF), Color(0xFFFFE0EA), Color(0xFFE2FBDD)],
    [Color(0xFFFFF8E6), Color(0xFFEFF5FF), Color(0xFFFFF0F4), Color(0xFFF0FFEE)],
    [Color(0xFFFFFCF2), Color(0xFFF7FAFF), Color(0xFFFFF8FA), Color(0xFFF8FFF7)],
  ];

  bool _target = false;
  Color _color = Colors.white;

  @override
  String get title => '흰색';
  @override
  String get hint => '완전히 하얀색일 때!';
  @override
  bool get isTarget => _target;
  @override
  bool get isShort => true;

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    _color = wantTarget ? Colors.white : pick(rnd, _nearWhite[difficulty]);
    _target = wantTarget;
  }

  @override
  void render(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
        size.width * 0.15, size.height * 0.1, size.width * 0.7, size.height * 0.8);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(20)),
        Paint()..color = _color);
  }
}

// ───────────────────────── 한 줄 만들기 (3목 / 4목) ─────────────────────────

class LineUpGame extends MiniGame {
  LineUpGame.three()
      : cols = 3,
        rows = 3,
        need = 3,
        fill = 0.7;
  LineUpGame.four()
      : cols = 7,
        rows = 4,
        need = 4,
        fill = 0.62;

  final int cols, rows, need;
  final double fill;

  bool _target = false;
  List<List<int>> _board = []; // 0 빈칸, 1 빨강, 2 노랑

  @override
  String get title => need == 3 ? '3목' : '4목';
  @override
  String get hint => '같은 색 $need개가 한 줄일 때!';
  @override
  bool get isTarget => _target;

  bool _hasLine(List<List<int>> b) {
    const dirs = [(1, 0), (0, 1), (1, 1), (1, -1)];
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final v = b[y][x];
        if (v == 0) continue;
        for (final (dx, dy) in dirs) {
          var k = 1;
          while (k < need) {
            final nx = x + dx * k, ny = y + dy * k;
            if (nx < 0 || ny < 0 || nx >= cols || ny >= rows) break;
            if (b[ny][nx] != v) break;
            k++;
          }
          if (k == need) return true;
        }
      }
    }
    return false;
  }

  @override
  void nextFrame(Random rnd, bool wantTarget) {
    for (var tries = 0; tries < 2000; tries++) {
      final b = List.generate(
          rows,
          (_) => List.generate(cols,
              (_) => rnd.nextDouble() < fill ? 1 + rnd.nextInt(2) : 0));
      if (_hasLine(b) == wantTarget) {
        _board = b;
        _target = wantTarget;
        return;
      }
    }
    // 드물게 못 찾으면 직접 만든다
    final b = List.generate(rows, (y) => List.generate(cols, (x) => 0));
    if (wantTarget) {
      for (var x = 0; x < need; x++) {
        b[0][x] = 1;
      }
    } else {
      b[0][0] = 1;
    }
    _board = b;
    _target = _hasLine(b);
  }

  @override
  void render(Canvas canvas, Size size) {
    final cell = min(size.width / cols, size.height / rows) * 0.92;
    final ox = (size.width - cell * cols) / 2;
    final oy = (size.height - cell * rows) / 2;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(ox, oy, cell * cols, cell * rows),
            Radius.circular(cell * 0.15)),
        Paint()..color = const Color(0xFF2C3E9E));
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final v = _board[y][x];
        final color = switch (v) {
          1 => const Color(0xFFFF4D4D),
          2 => const Color(0xFFFFD84D),
          _ => boardColor,
        };
        canvas.drawCircle(
            Offset(ox + (x + 0.5) * cell, oy + (y + 0.5) * cell),
            cell * 0.38,
            Paint()..color = color);
      }
    }
  }
}
