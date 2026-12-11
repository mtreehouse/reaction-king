import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:reaction_king/game/minigames/modes.dart';
import 'package:reaction_king/main.dart';

void main() {
  test('초성 추출', () {
    expect(ChoseongGame.choseong('고양이'), 'ㄱㅇㅇ');
    expect(ChoseongGame.choseong('떡볶이'), 'ㄸㅂㅇ');
  });

  test('모드 id가 겹치지 않는다', () {
    final ids = allModes.map((m) => m.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('모든 모드가 요청한 대로 정답/오답 문제를 만든다', () {
    final rnd = Random(42);
    for (final mode in allModes) {
      final game = mode.create();
      for (var i = 0; i < 150; i++) {
        final want = rnd.nextBool();
        game.nextFrame(rnd, want);
        final seconds = game.frameSeconds;
        if (seconds == null) {
          // 정적인 모드: 문제를 만들자마자 정답 여부가 정해진다
          expect(game.isTarget, want, reason: '${mode.id} #$i');
        } else {
          // 움직이는 모드: 프레임 동안 한 번이라도 정답 순간이 오는지
          var hit = false;
          for (var t = 0.0; t < seconds; t += 0.02) {
            game.update(0.02);
            if (game.isTarget) hit = true;
          }
          expect(hit, want, reason: '${mode.id} #$i');
        }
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
