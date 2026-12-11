import 'package:flutter/material.dart';

import '../game/minigames/modes.dart';
import '../theme.dart';
import 'common.dart';

class InfoScreen extends StatelessWidget {
  const InfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const body = TextStyle(color: AppColors.text, fontSize: 15, height: 1.6);
    const head = TextStyle(
        color: AppColors.text, fontSize: 18, fontWeight: FontWeight.w900);
    return PlainScaffold(
      title: '게임 방법',
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('규칙', style: head),
          const SizedBox(height: 6),
          const Text(
            '폰을 테이블 가운데 놓고 둘러앉아, 각자 자기 색 버튼을 맡습니다.\n'
            '라운드가 시작되면 모드 이름과 "언제 누를지"가 나옵니다. 다 읽었으면 아무 곳이나 눌러 시작하세요.\n'
            '문제가 계속 바뀌다가 조건이 맞는 순간, 가장 먼저 누른 사람이 1점!\n'
            '틀린 순간에 누르면 1점이 깎이고 그 판이 멈춥니다. 득점은 판이 파랗게, 실수는 빨갛게 바뀝니다.\n'
            '정해진 수만큼 정답이 나오면 다음 모드로 넘어가고, 모든 모드가 끝나면 점수가 가장 높은 사람이 이깁니다.',
            style: body,
          ),
          const SizedBox(height: 20),
          const Text('메뉴', style: head),
          const SizedBox(height: 6),
          const Text(
            '빠른 게임: 무작위 모드 10개, 라운드마다 정답 3번\n'
            '사용자 설정 게임: 모드·라운드당 점수·추가 설정을 직접 고름\n'
            '1인 연습: 혼자 반응 속도를 재고 최고 기록에 남김',
            style: body,
          ),
          const SizedBox(height: 20),
          Text('모드 ${allModes.length}종', style: head),
          const SizedBox(height: 6),
          for (final cat in ModeCategory.values) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 2),
              child: Text(cat.label,
                  style: const TextStyle(
                      color: AppColors.muted, fontWeight: FontWeight.w800)),
            ),
            for (final m in allModes.where((m) => m.category == cat))
              Text('• ${m.name} — ${m.create().hint}', style: body),
          ],
        ],
      ),
    );
  }
}
