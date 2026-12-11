import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'minigames/minigame.dart';
import 'minigames/modes.dart';
import 'player_button.dart';

class GameConfig {
  const GameConfig({
    required this.players,
    required this.targetScore,
    required this.frameSeconds,
    required this.modes,
  });

  final int players; // 2~4
  final int targetScore; // 이 점수에 먼저 도달하면 승리
  final double frameSeconds; // 문제가 바뀌는 평균 간격 (난이도)
  final List<ModeInfo> modes;
}

enum Phase { intro, playing, hitPause, over }

/// 진행 흐름:
/// intro(모드 소개) → playing(문제가 계속 바뀜) → 누군가 정답 타이밍에 탭
/// → hitPause(득점 연출) → 다음 모드 intro … → 목표 점수 도달 시 over
class ReactorGame extends FlameGame {
  ReactorGame(this.config);

  final GameConfig config;
  final Random rnd = Random();

  late List<int> scores;
  final List<PlayerButton> buttons = [];

  Phase phase = Phase.intro;
  double phaseTime = 0;
  ModeInfo? currentMode;
  late MiniGame current;
  double frameTime = 0;
  double frameDuration = 1;
  int missStreak = 0;
  bool _hasFrame = false;
  int? lastScorer;
  int? winner;

  // ───────── 초기화 / 레이아웃 ─────────

  @override
  Future<void> onLoad() async {
    scores = List.filled(config.players, 0);
    for (var i = 0; i < config.players; i++) {
      final b = PlayerButton(i);
      buttons.add(b);
      add(b);
    }
    _layout();
    _startMode();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (buttons.isNotEmpty) _layout();
  }

  double get _band => size.y * 0.16;

  Rect get _board =>
      Rect.fromLTWH(0, _band, size.x, size.y - _band * 2);

  void _layout() {
    final w = size.x, h = size.y, b = _band;
    final rects = <(Rect, double)>[];
    final bottomFull = (Rect.fromLTWH(0, h - b, w, b), 0.0);
    final topFull = (Rect.fromLTWH(0, 0, w, b), pi);
    final bl = (Rect.fromLTWH(0, h - b, w / 2, b), 0.0);
    final br = (Rect.fromLTWH(w / 2, h - b, w / 2, b), 0.0);
    final tr = (Rect.fromLTWH(w / 2, 0, w / 2, b), pi);
    final tl = (Rect.fromLTWH(0, 0, w / 2, b), pi);

    switch (config.players) {
      case 2:
        rects.addAll([bottomFull, topFull]);
      case 3:
        rects.addAll([bl, br, topFull]);
      default:
        rects.addAll([bl, br, tr, tl]);
    }
    for (var i = 0; i < buttons.length; i++) {
      final (r, angle) = rects[i];
      buttons[i]
        ..position = Vector2(r.center.dx, r.center.dy)
        ..size = Vector2(r.width, r.height)
        ..angle = angle;
    }
  }

  // ───────── 진행 ─────────

  void restart() {
    scores = List.filled(config.players, 0);
    winner = null;
    lastScorer = null;
    overlays.remove('gameOver');
    _startMode();
  }

  void _startMode() {
    final pool = config.modes.length > 1
        ? config.modes.where((m) => m.id != currentMode?.id).toList()
        : config.modes;
    final next = pool[rnd.nextInt(pool.length)];
    currentMode = next;
    current = next.create();
    phase = Phase.intro;
    phaseTime = 0;
    missStreak = 0;
    _hasFrame = false;
  }

  void _nextFrame() {
    // 움직이는 모드는 프레임이 길어서 정답 확률을 높이고 연속 제한을 줄인다
    final animated = current.frameSeconds != null;
    final wasTarget = _hasFrame && !animated && current.isTarget;
    bool want;
    if (wasTarget) {
      want = false; // 정답이 연달아 나오지 않게
    } else if (missStreak >= (animated ? 2 : 5)) {
      want = true; // 너무 오래 안 나오지 않게
    } else {
      want = rnd.nextDouble() < (animated ? 0.6 : 0.3);
    }
    current.nextFrame(rnd, want);
    _hasFrame = true;
    missStreak = want ? 0 : missStreak + 1;
    frameTime = 0;
    frameDuration = current.frameSeconds ??
        config.frameSeconds * (0.85 + rnd.nextDouble() * 0.3);
  }

  @override
  void update(double dt) {
    super.update(dt);
    phaseTime += dt;
    if (phase == Phase.intro) {
      if (phaseTime >= 1.8) {
        phase = Phase.playing;
        phaseTime = 0;
        _nextFrame();
      }
    } else if (phase == Phase.playing) {
      frameTime += dt;
      current.update(dt);
      if (frameTime >= frameDuration) _nextFrame();
    } else if (phase == Phase.hitPause) {
      if (phaseTime >= 1.3) {
        if (winner != null) {
          phase = Phase.over;
          overlays.add('gameOver');
        } else {
          _startMode();
        }
      }
    }
  }

  void onPlayerTap(int i) {
    if (i >= buttons.length) return;
    final b = buttons[i];
    if (phase != Phase.playing || b.lock > 0 || !_hasFrame) return;

    if (current.isTarget) {
      scores[i]++;
      b.feedback(correct: true, text: '+1');
      HapticFeedback.mediumImpact();
      lastScorer = i;
      if (scores[i] >= config.targetScore) winner = i;
      phase = Phase.hitPause;
      phaseTime = 0;
    } else {
      if (scores[i] > 0) scores[i]--;
      b.feedback(correct: false, text: '−1');
      b.lock = 1.0; // 1초간 버튼 잠금
      HapticFeedback.heavyImpact();
    }
  }

  // ───────── 그리기 ─────────

  @override
  void render(Canvas canvas) {
    final full = Rect.fromLTWH(0, 0, size.x, size.y);
    canvas.drawRect(
      full,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.bg1, AppColors.bg2, AppColors.bg1],
        ).createShader(full),
    );

    final board = _board.deflate(10);
    canvas.drawRRect(
      RRect.fromRectAndRadius(board, const Radius.circular(24)),
      Paint()..color = AppColors.board,
    );

    // 위쪽 반은 맞은편 플레이어용으로 180° 회전해서 같은 내용을 그린다
    final upper = Rect.fromLTRB(board.left, board.top, board.right, board.center.dy);
    final lower = Rect.fromLTRB(board.left, board.center.dy, board.right, board.bottom);
    _drawHalf(canvas, upper, flipped: true);
    _drawHalf(canvas, lower, flipped: false);

    // 가운데 구분선
    canvas.drawLine(
      Offset(board.left + 24, board.center.dy),
      Offset(board.right - 24, board.center.dy),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.12)
        ..strokeWidth = 2,
    );

    super.render(canvas); // 버튼들
  }

  void _drawHalf(Canvas canvas, Rect r, {required bool flipped}) {
    canvas.save();
    canvas.translate(r.center.dx, r.center.dy);
    if (flipped) canvas.rotate(pi);
    canvas.translate(-r.width / 2, -r.height / 2);
    final s = Size(r.width, r.height);
    canvas.clipRect(Offset.zero & s);

    final c = s.center(Offset.zero);
    const muted = Color(0xFFB9B2E6);

    if (phase == Phase.intro) {
      final t = (phaseTime / 0.35).clamp(0.0, 1.0);
      drawText(canvas, current.title, c - const Offset(0, 22),
          size: 34 + (1 - t) * 20,
          color: AppColors.text.withValues(alpha: t));
      drawText(canvas, current.hint, c + const Offset(0, 30),
          size: 18, color: muted, weight: FontWeight.w600,
          maxWidth: s.width * 0.9);
    } else if (_hasFrame) {
      drawText(canvas, current.hint, const Offset(0, 18) + Offset(c.dx, 0),
          size: 13, color: muted.withValues(alpha: 0.7),
          weight: FontWeight.w600);
      canvas.save();
      canvas.translate(0, 34);
      current.render(canvas, Size(s.width, s.height - 40));
      canvas.restore();

      if (phase == Phase.hitPause || phase == Phase.over) {
        canvas.drawRect(Offset.zero & s,
            Paint()..color = AppColors.board.withValues(alpha: 0.75));
        final p = lastScorer ?? 0;
        final label = winner != null ? 'P${p + 1} 승리!' : 'P${p + 1} 득점!';
        final pulse = 1 + 0.08 * sin(phaseTime * 12) * max(0, 1 - phaseTime);
        drawText(canvas, label, c,
            size: 40 * pulse,
            color: AppColors.players[p],
            weight: FontWeight.w900);
      }
    }
    canvas.restore();
  }
}
