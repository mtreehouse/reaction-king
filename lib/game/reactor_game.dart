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

  /// 0 쉬움 ~ 3 매우 어려움. 모드마다 원본 값대로 속도·개수가 바뀐다.
  final int difficulty;

  /// 모드가 바뀌기 전까지 나와야 하는 정답 수
  final int pointsPerRound;

  /// 플레이할 순서대로
  final List<ModeInfo> modes;

  /// 결과·소개 화면을 짧게 (원본 빠른 모드)
  final bool fastFeedback;

  /// 오답도 라운드 진행에 포함 (원본 countlosses)
  final bool countLosses;

  /// 빠른 모드(흰색·원 찾기 등)는 정답이 1번 더 필요 (원본 doublequick)
  final bool longerShortModes;
  final bool vibrate;
  final bool pauseButton;
  final bool adaptive;
  final int practiceTargets;

  bool get practice => players == 1;
}

/// 단계별 시간(초). 원본 게임의 타이머 값을 따른다.
class Timing {
  /// 모드 설명 화면. 시간이 지나도 넘어가지 않고, 누군가 아무 곳이나 눌러야 시작한다.
  /// 앞 라운드에서 누르던 손가락에 바로 넘어가지 않도록 이 시간 동안은 터치를 받지 않는다.
  static const introTapDelay = 0.6;
  static const ready = 1.2; // 문제가 나오기 전 대기 (원본 STATE_START)
  static const result = 2.0; // 누군가 누른 뒤 결과 표시
  static const roundEnd = 1.8; // 모드가 끝나고 다음 모드로 넘어가기 전
  /// 한 라운드(모드)에서 누군가 맞힌 정답이 최소 이만큼 나와야 다음 모드로 넘어간다.
  /// 설정한 정답 수가 더 작아도, 시간 제한에 걸려도 이 수는 채운다. (일시정지의 건너뛰기만 예외)
  static const minCorrectPerRound = 3;

  /// 판정 직후 판 전체를 파랑/빨강으로 덮는 시간. 정답 연출이 있는 모드는 그 뒤 색을 걷는다.
  static const resultFlash = 0.5;
  static const resultFade = 0.3;

  /// 정답 연출이 끝난 뒤 그대로 보여 주는 시간
  static const revealHold = 1.6;
  static const modeSoftLimit = 20.0; // 최소 정답을 채운 뒤 이 시간이 지나면 정답 1개 모자라도 넘어감
  static const modeHardLimit = 25.0; // 최소 정답을 채운 뒤 이 시간이 지나면 넘어감
}

enum Phase { intro, ready, playing, result, roundEnd, over }

const victoryShouts = ['잘했어!', '좋아!', '훌륭해!', '오예!', '나쁘지 않네.', '깔끔해.', '최고야!', '대단해!'];
const lossShouts = ['아차!', '이런!', '아이고!', '다음엔 잘할 거야.', '으악!', '더 잘할 수 있어!', '이건 좀…', '흠.'];

/// 게임 진행 (원본 4 Player Reactor 방식):
///
/// 1. [GameConfig.modes]를 순서대로 한다. 모드 하나 = 라운드 하나.
/// 2. 모드마다 intro(설명, 아무 곳이나 누르면 시작) → ready → playing을 돈다. playing 중 문제가 바뀌는 시점·움직임·
///    정답이 나오는 시점은 각 모드가 원본대로 정한다([MiniGame]).
/// 3. playing 중 누군가 누르면 그 판은 바로 멈춘다(result).
///    정답 순간이면 +1, 아니면 −1(0 아래로도 내려감). 아무도 안 누르고 지나간 정답은 벌점이 없다.
/// 4. 그 모드에서 정답이 [GameConfig.pointsPerRound]번(빠른 모드는 +1번, 최소 3번) 나오면
///    roundEnd(라운드 승자)를 거쳐 다음 모드로 간다. 아니면 같은 모드로 ready부터 다시.
///    한 모드가 너무 길어지면 시간 제한으로 넘어간다.
/// 5. 마지막 모드가 끝나면 over. 1인 연습은 정해진 정답 수가 지나면 끝난다.
class ReactorGame extends FlameGame {
  ReactorGame(this.config);

  final GameConfig config;
  final Random rnd = Random();

  List<int> scores = []; // 전체 점수
  List<int> roundScores = []; // 이번 라운드 점수
  final List<PlayerButton> buttons = [];
  PauseButton? pauseButton;
  BoardTapArea? boardTap;

  Phase phase = Phase.intro;
  double phaseTime = 0;
  int modeIndex = 0;
  late MiniGame current;
  ModeInfo get currentMode => config.modes[modeIndex % config.modes.length];

  /// 이번 라운드에 나온 정답(설정에 따라 오답 포함) 수와 필요한 수
  int roundProgress = 0;
  int roundTarget = 1;

  /// 이번 라운드에 누군가 맞힌 정답 수 (오답 제외)
  int roundCorrect = 0;
  double roundTime = 0;

  /// startRound를 부른 뒤인지 (판이 그려지는지)
  bool _hasFrame = false;

  /// 마지막으로 누른 사람과 정답 여부
  int? resultPlayer;
  bool resultCorrect = false;

  /// 이번 판정에서 정답 연출을 하는지, 정답 글자
  bool _revealing = false;
  String? _answer;

  double get _resultDuration => _revealing
      ? Timing.resultFlash +
          Timing.resultFade +
          current.revealSeconds +
          Timing.revealHold
      : Timing.result * _speed;

  /// 라운드 승자 (동점·0점이면 null)
  int? roundWinner;
  String _roundShout = '';

  // 1인 연습 기록
  double _clock = 0;
  double? _onset; // 정답 순간이 시작된 시각
  final List<double> reactions = [];
  int missed = 0;
  int wrong = 0;
  int targetsSeen = 0;

  double get _speed => config.fastFeedback ? 0.5 : 1.0;

  int get totalRounds => config.modes.length;

  // ───────── 초기화 / 레이아웃 ─────────

  @override
  Color backgroundColor() => AppColors.bg;

  @override
  Future<void> onLoad() async {
    // 판 아무 곳이나 눌러서 시작 (일시정지 버튼보다 아래에 깔린다)
    boardTap = BoardTapArea();
    add(boardTap!);
    for (var i = 0; i < max(1, config.players); i++) {
      final b = PlayerButton(i);
      buttons.add(b);
      add(b);
    }
    if (config.pauseButton) {
      pauseButton = PauseButton();
      add(pauseButton!);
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
  double get _band => size.y * (config.practice ? 0.2 : 2 / 7);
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
    boardTap
      ?..position = Vector2(bd.left, bd.top)
      ..size = Vector2(bd.width, bd.height);
    pauseButton?.position = config.practice
        ? Vector2(bd.right - 30, _practiceTop / 2)
        : Vector2(bd.right - 30, bd.center.dy);
  }

  // ───────── 진행 ─────────

  /// 점수를 0으로 돌리고 첫 모드부터 시작한다.
  void startMatch() {
    final n = max(1, config.players);
    scores = List.filled(n, 0);
    reactions.clear();
    missed = wrong = targetsSeen = 0;
    _onset = null;
    _startMode(0);
  }

  void restart() {
    overlays.remove('gameOver');
    overlays.remove('practiceOver');
    startMatch();
  }

  void _setPhase(Phase p) {
    phase = p;
    phaseTime = 0;
  }

  void _startMode(int index) {
    modeIndex = index;
    current = currentMode.create()..difficulty = config.difficulty;
    current.init(rnd);
    roundScores = List.filled(scores.length, 0);
    roundProgress = 0;
    roundCorrect = 0;
    roundTarget = max(
        Timing.minCorrectPerRound,
        config.pointsPerRound +
            (config.longerShortModes && currentMode.quick ? 1 : 0));
    roundTime = 0;
    resultPlayer = null;
    roundWinner = null;
    _hasFrame = false;
    _onset = null;
    _setPhase(Phase.intro);
  }

  void _toReady() {
    _hasFrame = false;
    _onset = null;
    _setPhase(Phase.ready);
  }

  bool get _roundFinished =>
      roundCorrect >= Timing.minCorrectPerRound &&
      (roundProgress >= roundTarget ||
          roundTime > Timing.modeHardLimit ||
          (roundTime > Timing.modeSoftLimit &&
              roundProgress >= roundTarget - 1));

  void _endRound({bool skipped = false}) {
    _onset = null;
    _setPhase(Phase.roundEnd);
    if (config.practice || skipped) {
      roundWinner = null;
      _roundShout = skipped ? '건너뜀' : '';
      return;
    }
    final best = roundScores.reduce(max);
    final winners = [
      for (var i = 0; i < roundScores.length; i++)
        if (roundScores[i] == best) i
    ];
    roundWinner = winners.length == 1 && best > 0 ? winners.first : null;
    _roundShout = roundWinner == null ? '무승부!' : pick(rnd, victoryShouts);
  }

  void _afterRoundEnd() {
    if (!config.practice && modeIndex + 1 >= totalRounds) {
      _setPhase(Phase.over);
      overlays.add('gameOver');
    } else {
      _startMode(modeIndex + 1);
    }
  }

  /// 정답 순간의 시작·끝을 기록 (1인 연습의 반응 시간·놓침 계산용)
  void _trackTarget() {
    final on = current.accepting && current.isTarget;
    if (on && _onset == null) {
      _onset = _clock;
    } else if (!on && _onset != null) {
      _onset = null;
      if (config.practice) {
        missed++;
        targetsSeen++;
        _checkPracticeDone();
      }
    }
  }

  void _checkPracticeDone() {
    if (config.practice && targetsSeen >= config.practiceTargets) {
      _setPhase(Phase.over);
      overlays.add('practiceOver');
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    advance(dt);
    _updateAdaptive();
  }

  /// 진행 단계를 [dt]초만큼 진행한다.
  void advance(double dt) {
    if (phase == Phase.over) return;
    phaseTime += dt;
    if (phase != Phase.roundEnd) roundTime += dt;
    switch (phase) {
      case Phase.intro:
        break; // onBoardTap을 기다린다
      case Phase.ready:
        if (phaseTime >= Timing.ready * _speed) {
          _setPhase(Phase.playing);
          current.startRound(rnd);
          _hasFrame = true;
        }
      case Phase.playing:
        _clock += dt;
        current.update(dt, rnd);
        _trackTarget();
      case Phase.result:
        if (_revealing) {
          final t = phaseTime - Timing.resultFlash - Timing.resultFade;
          if (t >= 0) current.reveal(t);
        }
        if (phaseTime >= _resultDuration) {
          if (config.practice && targetsSeen >= config.practiceTargets) {
            _checkPracticeDone();
          } else if (_roundFinished) {
            _endRound();
          } else {
            _toReady();
          }
        }
      case Phase.roundEnd:
        if (phaseTime >= Timing.roundEnd * _speed) _afterRoundEnd();
      case Phase.over:
        break;
    }
  }

  /// 적응 모드(2인): 앞서는 사람의 버튼을 점수 차만큼 작게
  void _updateAdaptive() {
    if (!config.adaptive || config.players != 2 || buttons.length < 2) return;
    final lead = scores[0] - scores[1];
    buttons[0].shrink = lead > 0 ? max(0.45, 1 - lead * 0.1) : 1;
    buttons[1].shrink = lead < 0 ? max(0.45, 1 + lead * 0.1) : 1;
  }

  void _haptic(bool heavy) {
    if (!config.vibrate) return;
    heavy ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
  }

  /// 설명 화면에서 아무 곳이나 누르면 시작한다.
  bool get canStart =>
      phase == Phase.intro && phaseTime >= Timing.introTapDelay;

  void onBoardTap() {
    if (canStart) _toReady();
  }

  void onPlayerTap(int i) {
    if (phase == Phase.intro) {
      onBoardTap();
      return;
    }
    if (i >= scores.length) return;
    // 문제가 나오고 있을 때만 받는다. 결과 표시·준비 중 터치는 무시.
    if (phase != Phase.playing || !_hasFrame || !current.accepting) return;

    resultPlayer = i;
    resultCorrect = current.isTarget;
    if (resultCorrect) {
      scores[i]++;
      roundScores[i]++;
      roundProgress++;
      roundCorrect++;
      if (_onset != null) {
        reactions.add(_clock - _onset!);
        targetsSeen++;
      }
    } else {
      scores[i]--;
      roundScores[i]--;
      wrong++;
      if (config.countLosses) roundProgress++;
    }
    _onset = null;
    _revealing = current.hasReveal;
    _answer = _revealing ? current.answerText : null;
    // 누른 순간부터 판정 화면임을 알린다 (연출 시계는 색이 걷힌 뒤부터 흐른다)
    if (_revealing) current.reveal(0);
    if (i < buttons.length) {
      buttons[i].feedback(
          correct: resultCorrect, text: resultCorrect ? '+1' : '−1');
    }
    _haptic(!resultCorrect);
    _setPhase(Phase.result);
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

  static const _muted = Color(0xFF9A9A9A);
  static const _good = Color(0xFF1565E0); // 득점: 파랑
  static const _wrong = Color(0xFFE0182D); // 실수: 빨강

  @override
  void render(Canvas canvas) {
    final bd = board.deflate(6);
    final rr = RRect.fromRectAndRadius(bd, const Radius.circular(16));
    canvas.drawRRect(rr, Paint()..color = AppColors.board);

    canvas.save();
    canvas.clipRRect(rr);

    // 공용 판: 원본처럼 옆으로 눕혀서 한 번만 그린다
    final showBoard =
        _hasFrame && (phase == Phase.playing || phase == Phase.result);
    if (showBoard) {
      canvas.save();
      canvas.translate(bd.center.dx, bd.center.dy);
      canvas.rotate(pi / 2);
      final logical = Size(bd.height, bd.width);
      canvas.translate(-logical.width / 2, -logical.height / 2);
      current.render(canvas, logical);
      canvas.restore();
    }

    // 결과: 판 전체를 득점은 파랑, 실수는 빨강으로.
    // 정답 연출이 있는 모드는 잠깐 덮었다가 옅은 색과 테두리만 남기고 판을 다시 보여 준다.
    if (phase == Phase.result && resultPlayer != null) {
      final col = resultCorrect ? _good : _wrong;
      final a = (phaseTime / 0.12).clamp(0.0, 1.0) * (1 - _coverFade * 0.85);
      canvas.drawRect(bd, Paint()..color = col.withValues(alpha: 0.92 * a));
      if (_revealing && _coverFade > 0) {
        canvas.drawRRect(
            rr.deflate(4),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 8
              ..color = col.withValues(alpha: _coverFade));
      }
    }

    // 글자는 각 플레이어 쪽을 향해 한 번씩 (1인 연습은 한 번)
    if (config.practice) {
      _drawHalf(canvas, bd, flipped: false);
    } else {
      final upper = Rect.fromLTRB(bd.left, bd.top, bd.right, bd.center.dy);
      final lower = Rect.fromLTRB(bd.left, bd.center.dy, bd.right, bd.bottom);
      _drawHalf(canvas, upper, flipped: true);
      _drawHalf(canvas, lower, flipped: false);
    }

    if (phase == Phase.playing) _drawProgress(canvas, bd);
    canvas.restore();

    if (config.practice) _drawPracticeBar(canvas);
    super.render(canvas); // 버튼들
  }

  /// 다음 문제까지 남은 시간. 원본처럼 판 옆쪽 가장자리에서 가운데로 줄어든다.
  void _drawProgress(Canvas canvas, Rect bd) {
    final p = current.progress;
    if (p == null) return;
    final len = (bd.height - 24) * p;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(bd.left + 7, bd.center.dy), width: 5, height: len),
          const Radius.circular(3)),
      Paint()..color = _muted.withValues(alpha: 0.6),
    );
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
    final c = s.center(Offset.zero);
    final roundInfo =
        config.practice ? '' : '라운드 ${modeIndex + 1} / $totalRounds';

    switch (phase) {
      case Phase.intro:
        _drawIntro(canvas, s, roundInfo);
      case Phase.ready:
        drawTextFit(canvas, current.hint,
            Rect.fromLTRB(s.width * 0.06, s.height * 0.12, s.width * 0.94,
                s.height * 0.64),
            maxSize: 20, minSize: 10, color: AppColors.text);
        final dots = '.' * (1 + (phaseTime * 3).floor() % 3);
        drawText(canvas, '준비$dots', Offset(c.dx, s.height * 0.75),
            size: 14, color: _muted, weight: FontWeight.w600);
        _drawRoundProgress(canvas, s);
      case Phase.playing:
        if (_hasFrame) current.renderFacing(canvas, s);
      case Phase.result:
        if (_hasFrame) current.renderFacing(canvas, s);
        _drawResult(canvas, s);
      case Phase.roundEnd:
        _drawRoundEnd(canvas, s, roundInfo);
      case Phase.over:
        break;
    }
    canvas.restore();
  }

  /// 판을 덮은 결과 색을 걷어 낸 정도 (0 = 덮음, 1 = 걷음). 정답 연출이 있는 모드만.
  double get _coverFade => !_revealing || phase != Phase.result
      ? 0
      : ((phaseTime - Timing.resultFlash) / Timing.resultFade).clamp(0.0, 1.0);

  void _drawResult(Canvas canvas, Size s) {
    final p = resultPlayer;
    if (p == null) return;
    final c = s.center(Offset.zero);
    if (_coverFade > 0) {
      _drawRevealLabels(canvas, s, p);
      return;
    }
    final String label;
    if (config.practice) {
      label = resultCorrect ? '득점 +1' : '실수 −1';
    } else {
      label = resultCorrect ? 'P${p + 1} 득점! +1' : 'P${p + 1} 실수! −1';
    }
    final pulse = 1 + 0.08 * sin(phaseTime * 12) * max(0, 1 - phaseTime);
    drawText(canvas, label, c - Offset(0, s.height * 0.06),
        size: 32 * pulse, color: Colors.white, weight: FontWeight.w900);
    // 누가 눌렀는지 색 띠
    final chip = Rect.fromCenter(
        center: c + Offset(0, s.height * 0.2), width: 64, height: 8);
    canvas.drawRRect(RRect.fromRectAndRadius(chip, const Radius.circular(4)),
        Paint()..color = AppColors.players[p]);
    _drawRoundProgress(canvas, s);
  }

  /// 정답 연출 중: 판 가운데를 비우고, 결과와 정답 글자를 플레이어 쪽 가장자리에 띄운다.
  void _drawRevealLabels(Canvas canvas, Size s, int p) {
    final col = resultCorrect ? _good : _wrong;
    final a = _coverFade;
    final String label;
    if (config.practice) {
      label = resultCorrect ? '득점 +1' : '실수 −1';
    } else {
      label = resultCorrect ? 'P${p + 1} 득점 +1' : 'P${p + 1} 실수 −1';
    }
    final w = s.width;
    final h = s.height;
    // 결과 (작은 띠) — 가장자리 쪽
    final tag = Rect.fromCenter(
        center: Offset(w / 2, h - 44), width: min(w * 0.6, 200), height: 30);
    canvas.drawRRect(RRect.fromRectAndRadius(tag, const Radius.circular(15)),
        Paint()..color = col.withValues(alpha: 0.95 * a));
    drawTextFit(canvas, label, tag.deflate(4),
        maxSize: 16, minSize: 9, color: Colors.white.withValues(alpha: a));
    // 정답 글자
    final ans = _answer;
    if (ans != null && ans.isNotEmpty) {
      final box = Rect.fromLTRB(w * 0.08, h - 112, w * 0.92, h - 64);
      canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(10)),
          Paint()..color = Colors.black.withValues(alpha: 0.72 * a));
      drawTextFit(canvas, ans, box.deflate(6),
          maxSize: 20, minSize: 10,
          color: const Color(0xFFFFD54F).withValues(alpha: a));
    }
    _drawRoundProgress(canvas, s);
  }

  /// 모드 설명. 잘리지 않게 칸 크기에 맞춰 글자를 줄이고, 아무 곳이나 누르면 시작한다.
  void _drawIntro(Canvas canvas, Size s, String roundInfo) {
    final t = (phaseTime / 0.3).clamp(0.0, 1.0);
    final w = s.width;
    final h = s.height;
    if (roundInfo.isNotEmpty) {
      drawText(canvas, roundInfo, Offset(w / 2, h * 0.09),
          size: 12, color: _muted.withValues(alpha: t), weight: FontWeight.w700);
    }
    drawTextFit(canvas, current.title,
        Rect.fromLTRB(w * 0.06, h * 0.15, w * 0.94, h * 0.38),
        maxSize: 30, minSize: 14,
        color: AppColors.text.withValues(alpha: t),
        weight: FontWeight.w900);
    drawTextFit(canvas, current.hint,
        Rect.fromLTRB(w * 0.06, h * 0.40, w * 0.94, h * 0.80),
        maxSize: 20, minSize: 10,
        color: const Color(0xFFFFD54F).withValues(alpha: t),
        weight: FontWeight.w800);
    if (canStart) {
      final blink = 0.45 + 0.55 * (0.5 + 0.5 * sin(phaseTime * 5));
      drawText(canvas, '아무 곳이나 눌러서 시작', Offset(w / 2, h * 0.9),
          size: 13, color: _muted.withValues(alpha: blink), weight: FontWeight.w700);
    }
  }

  /// 이 라운드에서 정답이 몇 번 나왔는지 (●○○)
  void _drawRoundProgress(Canvas canvas, Size s) {
    const r = 5.0, gap = 16.0;
    final y = s.height - 14;
    final shown = min(roundTarget, 12);
    final startX = s.width / 2 - (shown - 1) * gap / 2;
    for (var i = 0; i < shown; i++) {
      final paint = Paint()..color = _muted.withValues(alpha: 0.8);
      if (i >= roundProgress) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
      }
      canvas.drawCircle(Offset(startX + i * gap, y), r, paint);
    }
  }

  void _drawRoundEnd(Canvas canvas, Size s, String roundInfo) {
    final c = s.center(Offset.zero);
    drawText(canvas, roundInfo, Offset(c.dx, s.height * 0.2),
        size: 13, color: _muted, weight: FontWeight.w600);
    final w = roundWinner;
    if (w == null) {
      drawText(canvas, _roundShout.isEmpty ? '다음 모드!' : _roundShout,
          Offset(c.dx, s.height * 0.42),
          size: 26, color: AppColors.text, weight: FontWeight.w900);
    } else {
      drawText(canvas, 'P${w + 1} 라운드 승리', Offset(c.dx, s.height * 0.36),
          size: 24, color: AppColors.players[w], weight: FontWeight.w900);
      drawText(canvas, _roundShout, Offset(c.dx, s.height * 0.56),
          size: 16, color: AppColors.text, weight: FontWeight.w700);
    }
    if (config.practice) return;
    // 전체 점수
    final n = scores.length;
    final gap = min(80.0, s.width / (n + 0.5));
    final startX = c.dx - (n - 1) * gap / 2;
    for (var i = 0; i < n; i++) {
      drawText(canvas, 'P${i + 1} ${scores[i]}',
          Offset(startX + i * gap, s.height * 0.82),
          size: 15, color: AppColors.players[i], weight: FontWeight.w800);
    }
  }
}
