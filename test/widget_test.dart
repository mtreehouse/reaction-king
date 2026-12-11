import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:reaction_king/game/minigames/modes.dart';
import 'package:reaction_king/main.dart';

void main() {
  test('초성 추출', () {
    expect(ChoseongGame.choseong('고양이'), 'ㄱㅇㅇ');
    expect(ChoseongGame.choseong('떡볶이'), 'ㄸㅂㅇ');
  });

  test('모든 모드가 요청한 대로 정답/오답 문제를 만든다', () {
    final rnd = Random(42);
    for (final mode in allModes) {
      final game = mode.create();
      for (var i = 0; i < 200; i++) {
        final want = rnd.nextBool();
        game.nextFrame(rnd, want);
        expect(game.isTarget, want, reason: mode.id);
      }
    }
  });

  testWidgets('메뉴 화면이 뜬다', (tester) async {
    await tester.pumpWidget(const ReactionKingApp());
    expect(find.text('반응왕'), findsOneWidget);
    // 테스트 화면(800x600)에서는 시작 버튼이 아래쪽에 있어 스크롤해야 보인다
    await tester.scrollUntilVisible(find.text('시작'), 200);
    expect(find.text('시작'), findsOneWidget);
  });
}
