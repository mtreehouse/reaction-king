import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'minigames/minigame.dart';
import 'reactor_game.dart';

/// 화면 가장자리의 플레이어 버튼. 멀티터치로 동시에 눌러도 각각 인식된다.
///
/// 구성: 판 쪽 가장자리 띠에 할 일(원본처럼, 잘리지 않게 크기 맞춤),
/// 그 아래 큰 점수(연습 모드는 "탭!"), 왼쪽 아래 "P1", 오른쪽 아래 +1/−1 팝업.
class PlayerButton extends PositionComponent
    with TapCallbacks, HasGameReference<ReactorGame> {
  PlayerButton(this.index) : super(anchor: Anchor.center);

  final int index;

  double flash = 0;
  bool flashGood = true;
  double press = 0;
  String? popText;
  double popTime = 0;

  /// 적응 모드에서 앞서가는 사람의 버튼 크기 (1 = 원래 크기)
  double shrink = 1;

  Color get color => AppColors.players[index];

  Rect get _activeRect {
    final full = size.toRect().deflate(6);
    return Rect.fromCenter(
        center: full.center,
        width: full.width * shrink,
        height: full.height * shrink);
  }

  @override
  bool containsLocalPoint(Vector2 point) =>
      _activeRect.contains(Offset(point.x, point.y));

  @override
  void onTapDown(TapDownEvent event) {
    press = 1;
    game.onPlayerTap(index);
  }

  void feedback({required bool correct, required String text}) {
    flash = 1;
    flashGood = correct;
    popText = text;
    popTime = 0.8;
  }

  @override
  void update(double dt) {
    super.update(dt);
    flash = max(0, flash - dt * 3);
    press = max(0, press - dt * 8);
    popTime = max(0, popTime - dt);
  }

  @override
  void render(Canvas canvas) {
    final rect = _activeRect.deflate(press * 4);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    // 문제가 나오는 동안만 원래 색, 그 밖에는 어둡게
    final active = game.phase == Phase.playing;
    canvas.drawRRect(
        rr, Paint()..color = active ? color : Color.lerp(color, Colors.black, 0.45)!);
    if (flash > 0) {
      final c = flashGood ? Colors.white : const Color(0xFFFF1F3D);
      canvas.drawRRect(rr, Paint()..color = c.withValues(alpha: flash * 0.7));
    }

    final h = rect.height;
    const dark = Color(0xDD000000);

    // 판 쪽 가장자리 띠: 할 일 (원본 currentTaskUpper/Lower).
    // 칸에 맞춰 글자를 줄여 여러 줄로 그리므로 잘리지 않는다.
    final showHint = game.phase == Phase.playing ||
        game.phase == Phase.result ||
        game.phase == Phase.ready;
    final hintBand =
        Rect.fromLTRB(rect.left + 10, rect.top + 6, rect.right - 10, rect.top + h * 0.36);
    if (showHint) {
      drawTextFit(canvas, game.current.hint, hintBand,
          maxSize: min(17, h * 0.13), minSize: 9, color: dark);
    } else if (game.canStart) {
      drawTextFit(canvas, '눌러서 시작', hintBand,
          maxSize: min(17, h * 0.13), minSize: 9, color: dark);
    }

    // 가운데 아래: 점수 (연습 모드는 "탭!")
    final center = game.config.practice ? '탭!' : '${game.scores[index]}';
    final scoreY = rect.top + h * 0.36 + (h * 0.64) / 2;
    drawText(canvas, center, Offset(rect.center.dx, scoreY),
        size: min(h * 0.34, 56), color: dark, weight: FontWeight.w900);

    // 왼쪽 아래: 플레이어 번호
    if (!game.config.practice) {
      drawText(canvas, 'P${index + 1}',
          Offset(rect.left + 26, rect.bottom - h * 0.16),
          size: min(18, h * 0.16), color: dark, weight: FontWeight.w900);
    }

    // 오른쪽 아래: +1 / −1
    if (popTime > 0 && popText != null) {
      final t = popTime / 0.8;
      drawText(canvas, popText!,
          Offset(rect.right - 30, rect.bottom - h * 0.18 - (1 - t) * 10),
          size: min(22, h * 0.2),
          color: dark.withValues(alpha: t),
          weight: FontWeight.w900);
    }
  }
}

/// 가운데 판 전체를 덮는 투명한 터치 영역. 설명 화면에서 아무 곳이나 누르면 시작한다.
class BoardTapArea extends PositionComponent
    with TapCallbacks, HasGameReference<ReactorGame> {
  BoardTapArea() : super(priority: -1);

  @override
  void onTapDown(TapDownEvent event) => game.onBoardTap();
}

/// 게임판 가장자리의 작은 일시정지 버튼
class PauseButton extends PositionComponent
    with TapCallbacks, HasGameReference<ReactorGame> {
  PauseButton() : super(anchor: Anchor.center, size: Vector2.all(44));

  @override
  void onTapDown(TapDownEvent event) => game.openPause();

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(c, 17, Paint()..color = const Color(0xFF2A2A2A));
    final bar = Paint()..color = Colors.white;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: c - const Offset(5, 0), width: 4, height: 13),
            const Radius.circular(1)),
        bar);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: c + const Offset(5, 0), width: 4, height: 13),
            const Radius.circular(1)),
        bar);
  }
}
