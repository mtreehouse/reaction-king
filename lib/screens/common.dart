import 'package:flutter/material.dart';

import '../game/minigames/modes.dart';
import '../game/reactor_game.dart';
import '../settings.dart';
import '../theme.dart';
import 'game_screen.dart';

/// 설정으로 게임 설정을 만들어 게임 화면을 연다.
void startGame(BuildContext context, GameSettings s,
    {bool quick = false, bool practice = false}) {
  List<ModeInfo> modes;
  if (practice) {
    modes = [...allModes]..shuffle();
  } else if (quick) {
    // 빠른 게임: 전체 모드 중 무작위 10개, 라운드당 2점
    modes = ([...allModes]..shuffle()).take(10).toList();
  } else {
    modes = allModes.where((m) => s.modes.contains(m.id)).toList();
    if (s.randomOrder) modes.shuffle();
  }
  final config = GameConfig(
    players: practice ? 1 : s.players,
    difficulty: s.difficulty,
    pointsPerRound: (quick || practice) ? 2 : s.pointsPerRound,
    modes: modes,
    fastFeedback: s.fastFeedback,
    countLosses: s.countLosses,
    longerShortModes: s.longerShortModes,
    vibrate: s.vibrate,
    pauseButton: s.pauseButton,
    adaptive: s.adaptive && s.players == 2 && !practice,
  );
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => GameScreen(config: config)),
  );
}

/// 메뉴에 쓰는 큰 버튼
class MenuButton extends StatelessWidget {
  const MenuButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color = AppColors.surface,
    this.textColor = AppColors.text,
    this.big = false,
  });

  final String label;
  final VoidCallback onTap;
  final Color color;
  final Color textColor;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: SizedBox(
        width: double.infinity,
        height: big ? 64 : 52,
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: textColor,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: big ? 22 : 17, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}

/// 위쪽 제목줄이 있는 기본 화면
class PlainScaffold extends StatelessWidget {
  const PlainScaffold(
      {super.key, required this.title, required this.body, this.bottom});

  final String title;
  final Widget body;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        foregroundColor: AppColors.text,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(child: body),
      bottomNavigationBar: bottom == null ? null : SafeArea(child: bottom!),
    );
  }
}
