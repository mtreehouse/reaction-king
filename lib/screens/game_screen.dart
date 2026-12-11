import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../game/reactor_game.dart';
import '../settings.dart';
import '../theme.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.config});
  final GameConfig config;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final ReactorGame game = ReactorGame(widget.config);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        // 뒤로 가기 = 일시정지 (실수로 게임이 끝나지 않게)
        if (!didPop) {
          if (game.paused || game.phase == Phase.over) {
            Navigator.of(context).pop();
          } else {
            game.openPause();
          }
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: GameWidget<ReactorGame>(
            game: game,
            overlayBuilderMap: {
              'pause': (context, g) => PauseOverlay(game: g),
              'gameOver': (context, g) => GameOverOverlay(game: g),
              'practiceOver': (context, g) => PracticeOverOverlay(game: g),
            },
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.7),
      alignment: Alignment.center,
      child: Container(
        margin: const EdgeInsets.all(28),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1B1B),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

Widget _wideButton(String label, VoidCallback onTap, {bool primary = false}) =>
    Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: primary
            ? FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black),
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800)))
            : OutlinedButton(
                onPressed: onTap,
                child: Text(label, style: const TextStyle(fontSize: 16))),
      ),
    );

class PauseOverlay extends StatelessWidget {
  const PauseOverlay({super.key, required this.game});
  final ReactorGame game;

  @override
  Widget build(BuildContext context) {
    return _Card(children: [
      const Text('일시정지',
          style: TextStyle(
              fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.text)),
      const SizedBox(height: 12),
      _wideButton('이어하기', game.resume, primary: true),
      _wideButton('이 모드 건너뛰기', game.skipMode),
      _wideButton('메뉴로', () => Navigator.of(context).pop()),
    ]);
  }
}

class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({super.key, required this.game});
  final ReactorGame game;

  @override
  Widget build(BuildContext context) {
    final order = List.generate(game.scores.length, (i) => i)
      ..sort((a, b) => game.scores[b].compareTo(game.scores[a]));
    final best = game.scores[order.first];
    final winners = order.where((i) => game.scores[i] == best).toList();
    final rnd = Random();
    final title = winners.length > 1
        ? '무승부!'
        : 'P${winners.first + 1} 승리!';
    final titleColor =
        winners.length > 1 ? AppColors.text : AppColors.players[winners.first];
    final titleWidget = Text(title,
        style: TextStyle(
            fontSize: 38, fontWeight: FontWeight.w900, color: titleColor));

    return _Card(children: [
      RotatedBox(quarterTurns: 2, child: titleWidget), // 맞은편 플레이어용
      const SizedBox(height: 8),
      titleWidget,
      const SizedBox(height: 4),
      const Text('최종 점수', style: TextStyle(color: AppColors.muted)),
      const SizedBox(height: 10),
      for (var rank = 0; rank < order.length; rank++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                    color: AppColors.players[order[rank]],
                    borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: 8),
              Text('${rank + 1}위  P${order[rank] + 1}',
                  style: const TextStyle(
                      color: AppColors.text, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${game.scores[order[rank]]}점',
                  style: const TextStyle(
                      color: AppColors.text, fontWeight: FontWeight.w900)),
              const SizedBox(width: 10),
              SizedBox(
                width: 110,
                child: Text(
                  game.scores[order[rank]] == best
                      ? victoryShouts[rnd.nextInt(victoryShouts.length)]
                      : lossShouts[rnd.nextInt(lossShouts.length)],
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      _wideButton('또 하기', game.restart, primary: true),
      _wideButton('메뉴로', () => Navigator.of(context).pop()),
    ]);
  }
}

class PracticeOverOverlay extends StatefulWidget {
  const PracticeOverOverlay({super.key, required this.game});
  final ReactorGame game;

  @override
  State<PracticeOverOverlay> createState() => _PracticeOverOverlayState();
}

class _PracticeOverOverlayState extends State<PracticeOverOverlay> {
  late final PracticeRecord record;
  int? rank;

  @override
  void initState() {
    super.initState();
    final g = widget.game;
    final avg = g.reactions.isEmpty
        ? 9999
        : (g.reactions.reduce((a, b) => a + b) / g.reactions.length * 1000)
            .round();
    record = PracticeRecord(
      difficulty: g.config.difficulty,
      avgMs: avg,
      missed: g.missed,
      wrong: g.wrong,
      date: DateTime.now(),
    );
    PracticeRecord.add(record).then((r) {
      if (mounted) setState(() => rank = r);
    });
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(k, style: const TextStyle(color: AppColors.muted)),
          const Spacer(),
          Text(v,
              style: const TextStyle(
                  color: AppColors.text, fontWeight: FontWeight.w800)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final last = g.reactions.isEmpty
        ? '-'
        : '${g.reactions.last.toStringAsFixed(2)}초';
    return _Card(children: [
      const Text('연습 끝!',
          style: TextStyle(
              fontSize: 32, fontWeight: FontWeight.w900, color: AppColors.text)),
      Text('난이도 ${difficultyNames[g.config.difficulty]}',
          style: const TextStyle(color: AppColors.muted)),
      const SizedBox(height: 14),
      _row('평균 반응 시간',
          g.reactions.isEmpty ? '-' : '${(record.avgMs / 1000).toStringAsFixed(2)}초'),
      _row('마지막 반응', last),
      _row('맞힌 정답', '${g.reactions.length}개'),
      _row('놓친 정답', '${g.missed}개'),
      _row('오답', '${g.wrong}번'),
      _row('기록 점수 (낮을수록 좋음)', '${record.score}'),
      const SizedBox(height: 6),
      Text(rank == null ? '' : '이 난이도 $rank위 기록!',
          style: const TextStyle(
              color: Color(0xFFF5C518), fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      _wideButton('다시 하기', g.restart, primary: true),
      _wideButton('메뉴로', () => Navigator.of(context).pop()),
    ]);
  }
}
