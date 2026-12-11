import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'minigames/minigame.dart';
import 'reactor_game.dart';

/// 화면 가장자리의 플레이어 버튼. 멀티터치로 동시에 눌러도 각각 인식된다.
class PlayerButton extends PositionComponent
    with TapCallbacks, HasGameReference<ReactorGame> {
  PlayerButton(this.index) : super(anchor: Anchor.center);

  final int index;

  double flash = 0;
  Color flashColor = Colors.white;
  double lock = 0;
  double press = 0;
  String? popText;
  double popTime = 0;

  Color get color => AppColors.players[index];

  @override
  void onTapDown(TapDownEvent event) {
    press = 1;
    game.onPlayerTap(index);
  }

  void feedback({required bool correct, required String text}) {
    flash = 1;
    flashColor = correct ? Colors.white : const Color(0xFFFF2244);
    popText = text;
    popTime = 0.9;
  }

  @override
  void update(double dt) {
    super.update(dt);
    flash = max(0, flash - dt * 2.5);
    lock = max(0, lock - dt);
    press = max(0, press - dt * 6);
    popTime = max(0, popTime - dt);
  }

  @override
  void render(Canvas canvas) {
    final shrink = 10 + press * 6;
    final rect = size.toRect().deflate(shrink);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(28));
    final locked = lock > 0;
    final base = locked ? color.withValues(alpha: 0.25) : color;

    // 네온 글로우
    canvas.drawRRect(
      rr,
      Paint()
        ..color = base.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    // 본체 그라데이션
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(base, Colors.white, 0.3)!, base],
        ).createShader(rect),
    );
    if (flash > 0) {
      canvas.drawRRect(
          rr, Paint()..color = flashColor.withValues(alpha: flash * 0.8));
    }

    final dark = Colors.black.withValues(alpha: 0.75);

    // 플레이어 번호
    drawText(canvas, 'P${index + 1}',
        Offset(rect.left + 40, rect.center.dy),
        size: 24, color: dark, weight: FontWeight.w900);

    // 점수 점(목표 점수만큼)
    final target = game.config.targetScore;
    final score = game.scores[index];
    const pipR = 8.0;
    const gap = 24.0;
    final startX = rect.center.dx - (target - 1) * gap / 2;
    for (var i = 0; i < target; i++) {
      final c = Offset(startX + i * gap, rect.center.dy);
      if (i < score) {
        canvas.drawCircle(c, pipR, Paint()..color = dark);
      } else {
        canvas.drawCircle(
          c,
          pipR,
          Paint()
            ..color = dark
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    // +1 / −1 팝업
    if (popTime > 0 && popText != null) {
      final t = popTime / 0.9;
      drawText(canvas, popText!,
          Offset(rect.right - 44, rect.center.dy - (1 - t) * 14),
          size: 30, color: dark.withValues(alpha: t), weight: FontWeight.w900);
    }

    if (locked) {
      drawText(canvas, '너무 빨라요!',
          Offset(rect.center.dx, rect.top + 18),
          size: 14, color: Colors.white, weight: FontWeight.w700);
    }
  }
}
