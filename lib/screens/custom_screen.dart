import 'package:flutter/material.dart';

import '../game/minigames/modes.dart';
import '../settings.dart';
import '../theme.dart';
import 'common.dart';
import 'mode_select_screen.dart';

/// 사용자 설정 게임: 모드, 라운드당 점수, 추가 설정을 고르고 시작한다.
class CustomScreen extends StatefulWidget {
  const CustomScreen({super.key, required this.settings});
  final GameSettings settings;

  @override
  State<CustomScreen> createState() => _CustomScreenState();
}

class _CustomScreenState extends State<CustomScreen> {
  GameSettings get s => widget.settings;

  void _set(VoidCallback f) {
    setState(f);
    s.save();
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
        child: Text(t,
            style: const TextStyle(
                color: AppColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w800)),
      );

  Widget _switch(String title, String subtitle, bool value,
          void Function(bool) onChanged,
          {bool enabled = true}) =>
      SwitchListTile(
        title: Text(title, style: const TextStyle(color: AppColors.text)),
        subtitle:
            Text(subtitle, style: const TextStyle(color: AppColors.muted)),
        value: value,
        onChanged: enabled ? (v) => _set(() => onChanged(v)) : null,
      );

  @override
  Widget build(BuildContext context) {
    return PlainScaffold(
      title: '사용자 설정 게임',
      body: ListView(
        children: [
          _header('게임'),
          ListTile(
            title: const Text('게임 모드',
                style: TextStyle(color: AppColors.text)),
            subtitle: Text('${s.modes.length}/${allModes.length}개 선택됨',
                style: const TextStyle(color: AppColors.muted)),
            trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(
                    builder: (_) => ModeSelectScreen(settings: s)))
                .then((_) => setState(() {})),
          ),
          ListTile(
            title: const Text('라운드당 점수',
                style: TextStyle(color: AppColors.text)),
            subtitle: Text(
                '모드가 바뀌기 전까지 나와야 하는 정답 수(최소 3번). 지금: ${pointsLabel(s.pointsPerRound)}',
                style: const TextStyle(color: AppColors.muted)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final p in pointsChoices)
                  ChoiceChip(
                    label: Text(pointsLabel(p)),
                    selected: s.pointsPerRound == p,
                    onSelected: (_) => _set(() => s.pointsPerRound = p),
                  ),
              ],
            ),
          ),
          _header('추가 설정'),
          _switch('빠른 피드백', '모드 소개와 득점 후 기다리는 시간을 줄입니다',
              s.fastFeedback, (v) => s.fastFeedback = v),
          _switch('순서 무작위', '모드를 무작위 순서로 진행합니다', s.randomOrder,
              (v) => s.randomOrder = v),
          _switch('짧은 모드 늘리기', '흰색·원 찾기 같은 단순 반응 모드는 정답이 1번 더 필요',
              s.longerShortModes, (v) => s.longerShortModes = v),
          _switch('오답도 진행에 포함', '틀리게 누른 것도 라운드 진행에 셉니다',
              s.countLosses, (v) => s.countLosses = v),
          _switch('진동', '누를 때 진동합니다', s.vibrate, (v) => s.vibrate = v),
          _switch('일시정지 버튼', '게임 중 일시정지·건너뛰기·이어하기', s.pauseButton,
              (v) => s.pauseButton = v),
          _switch(
              '적응 모드 (2인 전용)',
              s.players == 2
                  ? '앞서가는 사람의 버튼이 점점 작아집니다'
                  : '메인 메뉴에서 2명을 골라야 쓸 수 있습니다',
              s.adaptive,
              (v) => s.adaptive = v,
              enabled: s.players == 2),
          const SizedBox(height: 16),
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: MenuButton(
          label: '게임 시작!',
          big: true,
          color: Colors.white,
          textColor: Colors.black,
          onTap: () => startGame(context, s),
        ),
      ),
    );
  }
}
