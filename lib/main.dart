import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/minigames/modes.dart';
import 'game/reactor_game.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const ReactionKingApp());
}

class ReactionKingApp extends StatelessWidget {
  const ReactionKingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '반응왕',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: AppColors.players[1],
        scaffoldBackgroundColor: AppColors.bg1,
        useMaterial3: true,
      ),
      home: const MenuScreen(),
    );
  }
}

// ───────────────────────── 메뉴 ─────────────────────────

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  int players = 4;
  int rounds = 10; // 0이면 고른 모드 전부
  int pointsPerMode = 2;
  int difficulty = 1;
  final Set<String> selected = allModes.map((m) => m.id).toSet();

  static const _diffNames = ['쉬움', '보통', '어려움', '매우 어려움'];

  void _start() {
    final config = GameConfig(
      players: players,
      rounds: rounds,
      pointsPerMode: pointsPerMode,
      difficulty: difficulty,
      modes: allModes.where((m) => selected.contains(m.id)).toList(),
    );
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen(config: config)),
    );
  }

  Widget _section(String label, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    color: Color(0xFFB9B2E6),
                    fontSize: 14,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );

  Widget _choices<T>(List<T> values, T current, String Function(T) label,
          void Function(T) onTap) =>
      Wrap(
        spacing: 8,
        children: [
          for (final v in values)
            ChoiceChip(
              label: Text(label(v)),
              selected: v == current,
              onSelected: (_) => setState(() => onTap(v)),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.bg1, AppColors.bg2],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
            children: [
              ShaderMask(
                shaderCallback: (r) => const LinearGradient(
                  colors: AppColors.players,
                ).createShader(r),
                child: const Text(
                  '반응왕',
                  style: TextStyle(
                      fontSize: 56,
                      fontWeight: FontWeight.w900,
                      color: Colors.white),
                ),
              ),
              const Text('폰 하나로 2~4명이 겨루는 순발력 게임',
                  style: TextStyle(color: Color(0xFFB9B2E6))),
              const SizedBox(height: 36),
              _section(
                  '인원',
                  _choices<int>([2, 3, 4], players, (v) => '$v명',
                      (v) => players = v)),
              _section(
                  '게임 수',
                  _choices<int>([5, 10, 15, 0], rounds,
                      (v) => v == 0 ? '고른 모드 전부' : '$v개',
                      (v) => rounds = v)),
              _section(
                  '모드당 정답 수 (빠른 모드는 +1)',
                  _choices<int>([1, 2, 3], pointsPerMode, (v) => '$v번',
                      (v) => pointsPerMode = v)),
              _section(
                  '난이도',
                  _choices<int>([0, 1, 2, 3], difficulty, (v) => _diffNames[v],
                      (v) => difficulty = v)),
              _section(
                '게임 모드 (${selected.length}/${allModes.length})',
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => setState(() =>
                              selected.addAll(allModes.map((m) => m.id))),
                          child: const Text('전체 선택'),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            selected
                              ..clear()
                              ..add(allModes.first.id);
                          }),
                          child: const Text('전체 해제'),
                        ),
                      ],
                    ),
                    for (final cat in ModeCategory.values) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 6),
                        child: Text(cat.label,
                            style: const TextStyle(
                                color: Color(0xFF8E87C0), fontSize: 13)),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final m
                              in allModes.where((m) => m.category == cat))
                            FilterChip(
                              label: Text(m.name),
                              selected: selected.contains(m.id),
                              onSelected: (on) => setState(() {
                                if (on) {
                                  selected.add(m.id);
                                } else if (selected.length > 1) {
                                  selected.remove(m.id);
                                }
                              }),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 60,
                child: FilledButton(
                  onPressed: _start,
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                  ),
                  child: const Text('시작',
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── 게임 화면 ─────────────────────────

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
    return Scaffold(
      backgroundColor: AppColors.bg1,
      body: SafeArea(
        child: GameWidget<ReactorGame>(
          game: game,
          overlayBuilderMap: {
            'gameOver': (context, g) => GameOverOverlay(game: g),
          },
        ),
      ),
    );
  }
}

class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({super.key, required this.game});
  final ReactorGame game;

  @override
  Widget build(BuildContext context) {
    final winners = game.winners;
    final draw = winners.length != 1;
    final color = draw ? AppColors.text : AppColors.players[winners.first];
    final title = Text(
        draw ? '무승부!' : 'P${winners.first + 1} 승리!',
        style: TextStyle(
            fontSize: 44, fontWeight: FontWeight.w900, color: color));

    // 점수 높은 순
    final order = [for (var i = 0; i < game.scores.length; i++) i]
      ..sort((a, b) => game.scores[b].compareTo(game.scores[a]));

    return Container(
      color: Colors.black.withValues(alpha: 0.6),
      alignment: Alignment.center,
      child: Container(
        margin: const EdgeInsets.all(32),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: AppColors.board,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: color, width: 2),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 40),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RotatedBox(quarterTurns: 2, child: title), // 맞은편 플레이어용
            const SizedBox(height: 12),
            title,
            const SizedBox(height: 12),
            for (final i in order)
              Text('P${i + 1}   ${game.scores[i]}점',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.players[i])),
            const SizedBox(height: 24),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('메뉴'),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: game.restart,
                  child: const Text('다시 하기'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
