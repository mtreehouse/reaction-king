import 'package:flutter/material.dart';

import '../settings.dart';
import '../theme.dart';
import 'common.dart';
import 'custom_screen.dart';
import 'highscore_screen.dart';
import 'info_screen.dart';

/// 메인 메뉴: 인원·난이도를 고르고 게임 방식을 선택한다.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, required this.settings});
  final GameSettings settings;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  GameSettings get s => widget.settings;

  void _set(VoidCallback f) {
    setState(f);
    s.save();
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t,
            style: const TextStyle(
                color: AppColors.muted,
                fontSize: 14,
                fontWeight: FontWeight.w700)),
      );

  Widget _playerPicker() {
    return Row(
      children: [
        for (final n in [2, 3, 4])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: GestureDetector(
                onTap: () => _set(() => s.players = n),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 64,
                  decoration: BoxDecoration(
                    color: s.players == n
                        ? AppColors.players[n - 1]
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('$n',
                          style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: s.players == n
                                  ? Colors.black
                                  : AppColors.text)),
                      Text('명',
                          style: TextStyle(
                              fontSize: 12,
                              color: s.players == n
                                  ? Colors.black87
                                  : AppColors.muted)),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _difficultyPicker() {
    return Row(
      children: [
        for (var d = 0; d < 4; d++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: GestureDetector(
                onTap: () => _set(() => s.difficulty = d),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: s.difficulty == d ? Colors.white : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(difficultyNames[d],
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: s.difficulty == d
                              ? Colors.black
                              : AppColors.text)),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
          children: [
            Row(
              children: [
                for (final c in AppColors.players)
                  Container(
                    width: 14,
                    height: 14,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                        color: c, borderRadius: BorderRadius.circular(3)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            const Text('반응왕',
                style: TextStyle(
                    fontSize: 52,
                    fontWeight: FontWeight.w900,
                    color: AppColors.text,
                    height: 1)),
            const SizedBox(height: 6),
            const Text('폰 하나로 최대 4명, 4가지 난이도',
                style: TextStyle(color: AppColors.muted, fontSize: 15)),
            _label('인원'),
            _playerPicker(),
            _label('난이도'),
            _difficultyPicker(),
            const SizedBox(height: 22),
            MenuButton(
              label: '빠른 게임',
              big: true,
              color: Colors.white,
              textColor: Colors.black,
              onTap: () => startGame(context, s, quick: true),
            ),
            MenuButton(
              label: '사용자 설정 게임',
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(
                      builder: (_) => CustomScreen(settings: s)))
                  .then((_) => setState(() {})),
            ),
            MenuButton(
              label: '1인 연습',
              onTap: () => startGame(context, s, practice: true),
            ),
            MenuButton(
              label: '최고 기록',
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const HighscoreScreen())),
            ),
            MenuButton(
              label: '게임 방법',
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const InfoScreen())),
            ),
          ],
        ),
      ),
    );
  }
}
