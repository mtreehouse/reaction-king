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
    required this.difficulty,
    required this.pointsPerRound,
    required this.modes,
    this.fastFeedback = false,
    this.countLosses = false,
    this.longerShortModes = true,
    this.vibrate = true,
    this.pauseButton = true,
    this.adaptive = false,
    this.practiceTargets = 20,
  });

  /// 1이면 1인 연습
  final int players;
  final int difficulty; // 0~3
  /// 모드가 바뀌기 전까지 나와야 하는 정답 수
  final int pointsPerRound;
  /// 플레이할 순서대로
  final List<ModeInfo> modes;
  final bool fastFeedback;
  final bool countLosses;
  final bool longerShortModes;
  final bool vibrate;
  final bool pauseButton;
  final bool adaptive;
  final int practiceTargets;

  bool get practice => players == 1;
}

enum Phase { intro, playing, hitPause, roundEnd, over }

const victoryShouts = ['잘했어!', '좋아!', '훌륭해!', '오예!', '나쁘지 않네.', '깔끔해.', '최고야!', '대단해!'];
const lossShouts = ['아차!', '이런!', '아이고!', '다음엔 잘할 거야.', '으악!', '더 잘할 수 있어!', '이건 좀…', '흠.'];

/// 게임 진행 (원본과 같은 구조):
///
/// 모드 하나 = 라운드 하나.
/// intro(모드 소개) → playing(문제가 계속 바뀜) → 정답 순간에 탭 → hitPause
/// → 라운드 정답 수를 채울 때까지 playing 반복 → roundEnd(라운드 승자)
/// → 다음 모드 … → 모든 모드가 끝나면 over.
class ReactorGame extends FlameGame {
  ReactorGame(this.config);

  final GameConfig config;
  final Random rnd = Random();

  late List<int> scores; // 전체 점수
  late List<int> roundScores; // 이번 라운드 점수
  final List<PlayerButton> buttons = [];
  PauseButton? pauseButton;

  Phase phase = Phase.intro;
  double phaseTime = 0;
  int modeIndex = 0;
  late MiniGame current;
  int roundProgress = 0; // 이번 라운드에 나온 정답(설정에 따라 오답 포함) 수
  double frameTime = 0;
  double frameDuration = 1;
  int missStreak = 0;
  bool _hasFrame = false;
  int? lastScorer;
  String _roundShout = '';

  // 1인 연습 기록
  double _clock = 0;
  double? _onset; // 정답 순간이 시작된 시각
  final List<double> reactions = [];
  int missed = 0;
  int wrong = 0;
  int targetsSeen = 0;

  // 시간 설정 (빠른 피드백이면 짧게)
  double get _introTime => config.fastFeedback ? 1.2 : 2.2;
  double get _hitPauseTime => config.fastFeedback ? 0.5 : 1.0;
  double get _roundEndTime => config.fastFeedback ? 1.2 : 2.4;
  double get _lockTime => config.fastFeedback ? 0.6 : 1.0;

  /// 난이도별 문제 교체 간격 (초)
  double get _frameSeconds => const [1.7, 1.3, 1.0, 0.75][config.difficulty];

  int get roundTarget =>
      config.pointsPerRound *
      (config.longerShortModes && current.isShort ? 2 : 1);

  int get totalRounds => config.modes.length;

  // ───────── 초기화 / 레이아웃 ─────────

  @override
  Color backgroundColor() => AppColors.bg;

  @override
  Future<void> onLoad() async {
    final n = max(1, config.players);
    scores = List.filled(n, 0);
    roundScores = List.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final b = PlayerButton(i);
      buttons.add(b);
      add(b);
    }
    if (config.pauseButton) {
      pauseButton = PauseButton();
      add(pauseButton!);
    }
    _layout();
    _startMode(0);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (buttons.isNotEmpty) _layout();
  }

  double get _band => size.y * (config.practice ? 0.2 : 0.15);
  double get _practiceTop => size.y * 0.07;

  Rect get board => config.practice
      ? Rect.fromLTWH(0, _practiceTop, size.x, size.y - _band - _practiceTop)
      : Rect.fromLTWH(0, _band, size.x, size.y - _band * 2);

  void _layout() {
    final w = size.x, h = size.y, b = _band;
    final bottomFull = (Rect.fromLTWH(0, h - b, w, b), 0.0);
    final topFull = (Rect.fromLTWH(0, 0, w, b), pi);
    final bl = (Rect.fromLTWH(0, h - b, w / 2, b), 0.0);
    final br = (Rect.fromLTWH(w / 2, h - b, w / 2, b), 0.0);
    final tr = (Rect.fromLTWH(w / 2, 0, w / 2, b), pi);
    final tl = (Rect.fromLTWH(0, 0, w / 2, b), pi);

    final rects = switch (config.players) {
      1 => [bottomFull],
      2 => [bottomFull, topFull],
      3 => [bl, br, topFull],
      _ => [bl, br, tr, tl],
    };
    for (var i = 0; i < buttons.length; i++) {
      final (r, angle) = rects[i];
      buttons[i]
        ..position = Vector2(r.center.dx, r.center.dy)
        ..size = Vector2(r.width, r.height)
        ..angle = angle;
    }
    final bd = board;
    pauseButton?.position = config.practice
        ? Vector2(bd.right - 30, _practiceTop / 2)
        : Vector2(bd.right - 30, bd.center.dy);
  }

  // ───────── 진행 ─────────

  void restart() {
    scores = List.filled(scores.length, 0);
    reactions.clear();
    missed = wrong = targetsSeen = 0;
    _onset = null;
    overlays.remove('gameOver');
    overlays.remove('practiceOver');
    _startMode(0);
  }

  void _startMode(int index) {
    modeIndex = index;
    current = config.modes[index % config.modes.length].create()
      ..difficulty = config.difficulty;
    roundScores = List.filled(scores.length, 0);
    roundProgress = 0;
    phase = Phase.intro;
    phaseTime = 0;
    missStreak = 0;
    _hasFrame = false;
    lastScorer = null;
    _onset = null;
  }

  void _nextFrame() {
    _closeTargetWindow(); // 놓친 정답 처리 (연습 기록)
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
        _frameSeconds * (0.85 + rnd.nextDouble() * 0.3);
    _trackTarget();
  }

  /// 정답 순간의 시작·끝을 기록 (1인 연습의 반응 시간·놓침 계산용)
  void _trackTarget() {
    if (current.isTarget && _onset == null) {
      _onset = _clock;
    } else if (!current.isTarget && _onset != null) {
      _closeTargetWindow();
    }
  }

  void _closeTargetWindow() {
    if (_onset == null) return;
    _onset = null;
    if (config.practice) {
      missed++;
      targetsSeen++;
      _checkPracticeDone();
    }
  }

  void _endRound({bool skipped = false}) {
    phase = Phase.roundEnd;
    phaseTime = 0;
    _onset = null;
    if (config.practice || skipped) {
      _roundShout = skipped ? '건너뜀' : '';
      return;
    }
    final best = roundScores.reduce(max);
    final winners = [for (var i = 0; i < roundScores.length; i++) if (roundScores[i] == best) i];
    lastScorer = winners.length == 1 && best > 0 ? winners.first : null;
    _roundShout = lastScorer == null ? '무승부!' : pick(rnd, victoryShouts);
  }

  void _afterRoundEnd() {
    if (modeIndex + 1 >= totalRounds && !config.practice) {
      phase = Phase.over;
      overlays.add('gameOver');
    } else {
      _startMode(modeIndex + 1);
    }
  }

  void _checkPracticeDone() {
    if (config.practice && targetsSeen >= config.practiceTargets) {
      phase = Phase.over;
      overlays.add('practiceOver');
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    phaseTime += dt;
    switch (phase) {
      case Phase.intro:
        if (phaseTime >= _introTime) {
          phase = Phase.playing;
          phaseTime = 0;
          _nextFrame();
        }
      case Phase.playing:
        _clock += dt;
        frameTime += dt;
        current.update(dt);
        _trackTarget();
        if (phase == Phase.playing && frameTime >= frameDuration) _nextFrame();
      case Phase.hitPause:
        if (phaseTime >= _hitPauseTime) {
          if (roundProgress >= roundTarget) {
            _endRound();
          } else {
            phase = Phase.playing;
            phaseTime = 0;
            _nextFrame();
          }
        }
      case Phase.roundEnd:
        if (phaseTime >= _roundEndTime) _afterRoundEnd();
      case Phase.over:
        break;
    }
    _updateAdaptive();
  }

  /// 적응 모드(2인): 앞서는 사람의 버튼을 점수 차만큼 작게
  void _updateAdaptive() {
    if (!config.adaptive || config.players != 2) return;
    final lead = scores[0] - scores[1];
    buttons[0].shrink = lead > 0 ? max(0.45, 1 - lead * 0.1) : 1;
    buttons[1].shrink = lead < 0 ? max(0.45, 1 + lead * 0.1) : 1;
  }

  void _haptic(bool heavy) {
    if (!config.vibrate) return;
    heavy ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
  }

  void onPlayerTap(int i) {
    if (i >= buttons.length) return;
    final b = buttons[i];
    if (phase != Phase.playing || b.lock > 0 || !_hasFrame) return;

    if (current.isTarget) {
      scores[i]++;
      roundScores[i]++;
      roundProgress++;
      b.feedback(correct: true, text: '+1');
      _haptic(false);
      lastScorer = i;
      if (_onset != null) {
        reactions.add(_clock - _onset!);
        targetsSeen++;
        _onset = null;
      }
      phase = Phase.hitPause;
      phaseTime = 0;
      _checkPracticeDone();
    } else {
      if (scores[i] > 0) scores[i]--;
      if (roundScores[i] > 0) roundScores[i]--;
      wrong++;
      b.feedback(correct: false, text: '−1');
      b.lock = _lockTime;
      _haptic(true);
      if (config.countLosses) {
        roundProgress++;
        if (roundProgress >= roundTarget) _endRound();
      }
    }
  }

  // ───────── 일시정지 ─────────

  void openPause() {
    if (phase == Phase.over || paused) return;
    pauseEngine();
    overlays.add('pause');
  }

  void resume() {
    overlays.remove('pause');
    resumeEngine();
  }

  void skipMode() {
    overlays.remove('pause');
    resumeEngine();
    if (phase != Phase.over) _endRound(skipped: true);
  }

  // ───────── 그리기 ─────────

  @override
  void render(Canvas canvas) {
    final bd = board.deflate(6);
    canvas.drawRRect(RRect.fromRectAndRadius(bd, const Radius.circular(16)),
        Paint()..color = boardColor);

    if (config.practice) {
      _drawHalf(canvas, bd, flipped: false);
      _drawPracticeBar(canvas);
    } else {
      final upper = Rect.fromLTRB(bd.left, bd.top, bd.right, bd.center.dy);
      final lower = Rect.fromLTRB(bd.left, bd.center.dy, bd.right, bd.bottom);
      _drawHalf(canvas, upper, flipped: true);
      _drawHalf(canvas, lower, flipped: false);
      canvas.drawLine(Offset(bd.left + 16, bd.center.dy),
          Offset(bd.right - 60, bd.center.dy),
          Paint()
            ..color = const Color(0x33000000)
            ..strokeWidth = 1.5);
    }
    super.render(canvas); // 버튼들
  }

  void _drawPracticeBar(Canvas canvas) {
    final avg = reactions.isEmpty
        ? '-'
        : '${(reactions.reduce((a, b) => a + b) / reactions.length).toStringAsFixed(2)}초';
    final text =
        '정답 ${reactions.length}/${config.practiceTargets}   평균 $avg   놓침 $missed   오답 $wrong';
    drawText(canvas, text, Offset(size.x / 2 - 20, _practiceTop / 2),
        size: 14, color: AppColors.text, weight: FontWeight.w600);
  }

  void _drawHalf(Canvas canvas, Rect r, {required bool flipped}) {
    canvas.save();
    canvas.translate(r.center.dx, r.center.dy);
    if (flipped) canvas.rotate(pi);
    canvas.translate(-r.width / 2, -r.height / 2);
    final s = Size(r.width, r.height);
    canvas.clipRect(Offset.zero & s);
    final c = s.center(Offset.zero);
    // 일반 반쪽은 위쪽 가장자리가 판 가운데(구분선) 쪽이다
    final roundInfo = config.practice
        ? ''
        : '라운드 ${modeIndex + 1}/$totalRounds';

    switch (phase) {
      case Phase.intro:
        final t = (phaseTime / 0.3).clamp(0.0, 1.0);
        drawText(canvas, roundInfo, Offset(c.dx, s.height * 0.16),
            size: 13, color: inkMuted, weight: FontWeight.w600);
        drawText(canvas, current.title, c - const Offset(0, 10),
            size: 30 + (1 - t) * 14,
            color: ink.withValues(alpha: t),
            weight: FontWeight.w900,
            maxWidth: s.width * 0.9);
        drawText(canvas, current.hint, c + Offset(0, 30 + s.height * 0.05),
            size: 17, color: const Color(0xFF333333), weight: FontWeight.w600,
            maxWidth: s.width * 0.9);
      case Phase.playing || Phase.hitPause:
        drawText(canvas, current.hint, Offset(c.dx, 14),
            size: 12, color: inkMuted, weight: FontWeight.w600,
            maxWidth: s.width * 0.75);
        canvas.save();
        canvas.translate(0, 28);
        if (_hasFrame) current.render(canvas, Size(s.width, s.height - 32));
        canvas.restore();
        if (phase == Phase.hitPause && lastScorer != null) {
          canvas.drawRect(Offset.zero & s,
              Paint()..color = boardColor.withValues(alpha: 0.6));
          final p = lastScorer!;
          drawText(
              canvas,
              config.practice ? '+1' : 'P${p + 1} +1',
              c,
              size: 40,
              color: AppColors.players[p],
              weight: FontWeight.w900);
        }
      case Phase.roundEnd:
        drawText(canvas, roundInfo, Offset(c.dx, s.height * 0.16),
            size: 13, color: inkMuted, weight: FontWeight.w600);
        if (config.practice || lastScorer == null) {
          drawText(canvas, _roundShout.isEmpty ? '다음 모드!' : _roundShout, c,
              size: 30, weight: FontWeight.w900);
        } else {
          final p = lastScorer!;
          drawText(canvas, 'P${p + 1} 라운드 승리', c - const Offset(0, 16),
              size: 28, color: AppColors.players[p], weight: FontWeight.w900);
          drawText(canvas, _roundShout, c + const Offset(0, 22),
              size: 18, weight: FontWeight.w700);
        }
      case Phase.over:
        break;
    }
    canvas.restore();
  }
}
