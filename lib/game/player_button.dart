import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'minigames/minigame.dart';
import 'reactor_game.dart';

/// 화면 가장자리의 플레이어 버튼. 멀티터치로 동시에 눌러도 각각 인식된다.
///
/// 구성: 왼쪽 위에 작은 "P1", 가운데 큰 점수(연습 모드는 "탭!"),
/// 오른쪽 위에 +1/−1 팝업, 판 쪽 가장자리 가운데에 할 일(원본처럼).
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

    // 왼쪽 위: 플레이어 번호
    if (!game.config.practice) {
      drawText(canvas, 'P${index + 1}',
          Offset(rect.left + 26, rect.top + h * 0.2),
          size: min(18, h * 0.18), color: dark, weight: FontWeight.w900);
    }

    // 가운데: 점수 (연습 모드는 "탭!")
    final center = game.config.practice ? '탭!' : '${game.scores[index]}';
    drawText(canvas, center, rect.center,
        size: min(h * 0.42, 64), color: dark, weight: FontWeight.w900);

    // 판 쪽 가장자리: 할 일 (원본 currentTaskUpper/Lower)
    if (game.phase == Phase.playing || game.phase == Phase.result) {
      drawText(canvas, game.current.hint,
          Offset(rect.center.dx, rect.top + min(22, h * 0.14)),
          size: min(15, h * 0.1),
          color: dark,
          weight: FontWeight.w800,
          maxWidth: max(40, rect.width - 130));
    }

    // 오른쪽 위: +1 / −1
    if (popTime > 0 && popText != null) {
      final t = popTime / 0.8;
      drawText(canvas, popText!,
          Offset(rect.right - 30, rect.top + h * 0.22 - (1 - t) * 10),
          size: min(22, h * 0.22),
          color: dark.withValues(alpha: t),
          weight: FontWeight.w900);
    }
  }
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
