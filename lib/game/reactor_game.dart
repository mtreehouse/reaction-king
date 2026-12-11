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
    required this.rounds,
    required this.pointsPerMode,
    required this.difficulty,
    required this.modes,
  });

  final int players; // 2~4
  final int rounds; // 이번 게임에서 할 모드 수. 0이면 고른 모드 전부
  final int pointsPerMode; // 모드 하나에서 나와야 하는 정답 수 (빠른 모드는 +1)
  final int difficulty; // 0 쉬움 ~ 3 매우 어려움. 모드마다 원본 값대로 속도·개수가 바뀐다
  final List<ModeInfo> modes;
}

/// 단계별 시간(초). 원본 게임의 타이머 값을 따른다.
class Timing {
  static const intro = 2.0; // "게임 n / N" + 모드 소개
  static const ready = 1.2; // 문제가 나오기 전 대기
  static const result = 2.0; // 누군가 누른 뒤 결과 표시
  static const switching = 1.5; // 모드가 끝나고 다음 모드로 넘어가기 전
  static const modeSoftLimit = 20.0; // 이 시간이 지나면 정답 1개 모자라도 넘어감
  static const modeHardLimit = 25.0; // 이 시간이 지나면 무조건 넘어감
}

enum Phase { intro, ready, playing, result, switching, over }

/// 진행 흐름 (원본 4 Player Reactor 방식):
///
/// 1. 고른 모드를 섞어 [GameConfig.rounds]개만큼 차례로 한다. 같은 모드는 다시 나오지 않는다.
/// 2. 모드마다 intro → ready → playing을 돈다. playing 중 문제가 바뀌는 시점·움직임·
///    정답이 나오는 시점은 각 모드가 원본대로 정한다([MiniGame]).
/// 3. playing 중 누군가 누르면 그 판은 바로 멈춘다(result).
///    정답 순간이면 +1, 아니면 −1(0 아래로도 내려감). 아무도 안 누르고 지나간 정답은 벌점이 없다.
/// 4. 그 모드에서 정답이 [GameConfig.pointsPerMode]번(빠른 모드는 +1번) 나오면
///    switching을 거쳐 다음 모드로 간다. 아니면 같은 모드로 ready부터 다시.
///    한 모드가 너무 길어지면 시간 제한으로 넘어간다.
/// 5. 마지막 모드가 끝나면 over. 점수가 가장 높은 사람이 이기고, 같으면 무승부.
class ReactorGame extends FlameGame {
  ReactorGame(this.config);

  final GameConfig config;
  final Random rnd = Random();

  List<int> scores = [];
  final List<PlayerButton> buttons = [];

  List<ModeInfo> playlist = [];
  int modeIndex = -1;

  Phase phase = Phase.intro;
  double phaseTime = 0;
  late MiniGame current;
  ModeInfo get currentMode => playlist[modeIndex];

  /// 현재 모드에서 나온 정답 수와 필요한 정답 수
  int modeHits = 0;
  int modeNeeded = 1;
  double modeTime = 0;

  /// startRound를 부른 뒤인지 (판이 그려지는지)
  bool _hasFrame = false;

  /// 마지막으로 누른 사람과 정답 여부
  int? resultPlayer;
  bool resultCorrect = false;

  /// 게임이 끝났을 때 1등(동점이면 여러 명)
  List<int> winners = [];

  // ───────── 초기화 / 레이아웃 ─────────

  @override
  Future<void> onLoad() async {
    for (var i = 0; i < config.players; i++) {
      final b = PlayerButton(i);
      buttons.add(b);
      add(b);
    }
    _layout();
    startMatch();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (buttons.isNotEmpty) _layout();
  }

  /// 플레이어 버튼 높이. 원본처럼 위·아래 2/7씩, 가운데 3/7이 판이다.
  double get _band => size.y * 2 / 7;

  Rect get _board => Rect.fromLTWH(0, _band, size.x, size.y - _band * 2);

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

  /// 점수를 0으로 돌리고 모드 순서를 새로 섞어 처음부터 시작한다.
  void startMatch() {
    scores = List.filled(config.players, 0);
    winners = [];
    resultPlayer = null;
    final pool = [...config.modes]..shuffle(rnd);
    final count = config.rounds <= 0 ? pool.length : min(config.rounds, pool.length);
    playlist = pool.take(count).toList();
    modeIndex = -1;
    _nextMode();
  }

  void restart() {
    overlays.remove('gameOver');
    startMatch();
  }

  void _setPhase(Phase p) {
    phase = p;
    phaseTime = 0;
  }

  void _nextMode() {
    modeIndex++;
    if (modeIndex >= playlist.length) {
      modeIndex = playlist.length - 1;
      final best = scores.reduce(max);
      winners = [
        for (var i = 0; i < scores.length; i++)
          if (scores[i] == best) i
      ];
      _setPhase(Phase.over);
      overlays.add('gameOver');
      return;
    }
    current = currentMode.create()..difficulty = config.difficulty;
    current.init(rnd);
    modeHits = 0;
    modeNeeded = config.pointsPerMode + (currentMode.quick ? 1 : 0);
    modeTime = 0;
    resultPlayer = null;
    _hasFrame = false;
    _setPhase(Phase.intro);
  }

  void _toReady() {
    _hasFrame = false;
    _setPhase(Phase.ready);
  }

  bool get _modeFinished =>
      modeHits >= modeNeeded ||
      modeTime > Timing.modeHardLimit ||
      (modeTime > Timing.modeSoftLimit && modeHits >= modeNeeded - 1);

  @override
  void update(double dt) {
    super.update(dt);
    advance(dt);
  }

  /// 진행 단계를 [dt]초만큼 진행한다. (테스트에서 직접 부른다)
  void advance(double dt) {
    if (phase == Phase.over) return;
    phaseTime += dt;
    modeTime += dt;
    switch (phase) {
      case Phase.intro:
        if (phaseTime >= Timing.intro) _toReady();
      case Phase.ready:
        if (phaseTime >= Timing.ready) {
          _setPhase(Phase.playing);
          current.startRound(rnd);
          _hasFrame = true;
        }
      case Phase.playing:
        current.update(dt, rnd);
      case Phase.result:
        if (phaseTime >= Timing.result) {
          if (_modeFinished) {
            _setPhase(Phase.switching);
          } else {
            _toReady();
          }
        }
      case Phase.switching:
        if (phaseTime >= Timing.switching) _nextMode();
      case Phase.over:
        break;
    }
  }

  void onPlayerTap(int i) {
    if (i >= config.players) return;
    // 문제가 나오고 있을 때만 받는다. 결과 표시·준비 중 터치는 무시.
    if (phase != Phase.playing || !_hasFrame || !current.accepting) return;

    resultPlayer = i;
    resultCorrect = current.isTarget;
    if (resultCorrect) {
      scores[i]++;
      modeHits++;
    } else {
      scores[i]--;
    }
    if (i < buttons.length) {
      buttons[i].feedback(correct: resultCorrect, text: resultCorrect ? '+1' : '−1');
    }
    HapticFeedback.mediumImpact();
    _setPhase(Phase.result);
  }

  // ───────── 그리기 ─────────

  static const _muted = Color(0xFFB9B2E6);
  static const _wrong = Color(0xFFFF2244);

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

    final board = _board.deflate(6);
    final rr = RRect.fromRectAndRadius(board, const Radius.circular(18));
    canvas.drawRRect(rr, Paint()..color = AppColors.board);

    if (playlist.isNotEmpty) {
      canvas.save();
      canvas.clipRRect(rr);

      // 공용 판: 원본처럼 옆으로 눕혀서 한 번만 그린다
      final showBoard = _hasFrame &&
          (phase == Phase.playing || phase == Phase.result);
      if (showBoard) {
        canvas.save();
        canvas.translate(board.center.dx, board.center.dy);
        canvas.rotate(pi / 2);
        final logical = Size(board.height, board.width);
        canvas.translate(-logical.width / 2, -logical.height / 2);
        current.render(canvas, logical);
        canvas.restore();
      }

      // 글자는 각 플레이어 쪽을 향해 한 번씩
      final upper =
          Rect.fromLTRB(board.left, board.top, board.right, board.center.dy);
      final lower =
          Rect.fromLTRB(board.left, board.center.dy, board.right, board.bottom);
      _drawHalf(canvas, upper, flipped: true);
      _drawHalf(canvas, lower, flipped: false);

      if (phase == Phase.playing) _drawProgress(canvas, board);
      canvas.restore();
    }

    super.render(canvas); // 버튼들
  }

  /// 다음 문제까지 남은 시간. 원본처럼 판 옆쪽 가장자리에서 가운데로 줄어든다.
  void _drawProgress(Canvas canvas, Rect board) {
    final p = current.progress;
    if (p == null) return;
    final len = (board.height - 24) * p;
    final x = board.right - 7;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(x, board.center.dy), width: 5, height: len),
          const Radius.circular(3)),
      Paint()..color = _muted.withValues(alpha: 0.55),
    );
  }

  void _drawHalf(Canvas canvas, Rect r, {required bool flipped}) {
    canvas.save();
    canvas.translate(r.center.dx, r.center.dy);
    if (flipped) canvas.rotate(pi);
    canvas.translate(-r.width / 2, -r.height / 2);
    final s = Size(r.width, r.height);
    final c = s.center(Offset.zero);

    switch (phase) {
      case Phase.intro:
        final t = (phaseTime / 0.35).clamp(0.0, 1.0);
        drawText(canvas, '게임 ${modeIndex + 1} / ${playlist.length}',
            Offset(c.dx, s.height * 0.22),
            size: 14, color: _muted.withValues(alpha: t), weight: FontWeight.w700);
        drawText(canvas, current.title, Offset(c.dx, s.height * 0.5),
            size: 30 + (1 - t) * 16,
            color: AppColors.text.withValues(alpha: t));
        drawText(canvas, current.hint, Offset(c.dx, s.height * 0.8),
            size: 15, color: _muted, weight: FontWeight.w600,
            maxWidth: s.width * 0.9);
      case Phase.ready:
        drawText(canvas, current.hint, Offset(c.dx, s.height * 0.45),
            size: 18, color: AppColors.text, weight: FontWeight.w700,
            maxWidth: s.width * 0.9);
        final dots = '.' * (1 + (phaseTime * 3).floor() % 3);
        drawText(canvas, '준비$dots', Offset(c.dx, s.height * 0.75),
            size: 14, color: _muted, weight: FontWeight.w600);
        _drawModeProgress(canvas, s);
      case Phase.playing:
        if (_hasFrame) current.renderFacing(canvas, s);
      case Phase.result:
        if (_hasFrame) current.renderFacing(canvas, s);
        _drawResult(canvas, s);
      case Phase.switching:
        _drawScoreboard(canvas, s, '다음 게임');
      case Phase.over:
        break;
    }
    canvas.restore();
  }

  void _drawResult(Canvas canvas, Size s) {
    final p = resultPlayer;
    if (p == null) return;
    final c = s.center(Offset.zero);
    canvas.drawRect(Offset.zero & s,
        Paint()..color = AppColors.board.withValues(alpha: 0.6));
    final label = resultCorrect ? 'P${p + 1} 득점!' : 'P${p + 1} 실수! −1';
    final color = resultCorrect ? AppColors.players[p] : _wrong;
    final pulse = 1 + 0.08 * sin(phaseTime * 12) * max(0, 1 - phaseTime);
    drawText(canvas, label, c,
        size: 32 * pulse, color: color, weight: FontWeight.w900);
    _drawModeProgress(canvas, s);
  }

  /// 이 모드에서 정답이 몇 번 나왔는지 (●○○)
  void _drawModeProgress(Canvas canvas, Size s) {
    const r = 5.0, gap = 16.0;
    final y = s.height - 14;
    final startX = s.width / 2 - (modeNeeded - 1) * gap / 2;
    for (var i = 0; i < modeNeeded; i++) {
      final o = Offset(startX + i * gap, y);
      final paint = Paint()..color = _muted.withValues(alpha: 0.8);
      if (i >= modeHits) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
      }
      canvas.drawCircle(o, r, paint);
    }
  }

  void _drawScoreboard(Canvas canvas, Size s, String title) {
    final c = s.center(Offset.zero);
    drawText(canvas, title, Offset(c.dx, s.height * 0.28),
        size: 20, color: AppColors.text, weight: FontWeight.w800);
    final n = scores.length;
    final gap = min(90.0, s.width / (n + 0.5));
    final startX = c.dx - (n - 1) * gap / 2;
    for (var i = 0; i < n; i++) {
      final x = startX + i * gap;
      drawText(canvas, 'P${i + 1}', Offset(x, s.height * 0.55),
          size: 13, color: AppColors.players[i], weight: FontWeight.w700);
      drawText(canvas, '${scores[i]}', Offset(x, s.height * 0.78),
          size: 24, color: AppColors.players[i], weight: FontWeight.w900);
    }
  }
}
