import 'dart:math';

import 'package:flame/game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reaction_king/game/minigames/modes.dart';
import 'package:reaction_king/game/reactor_game.dart';
import 'package:reaction_king/main.dart';
import 'package:reaction_king/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 테스트용 게임에는 화면 오버레이가 없으니 빈 위젯으로 등록한다.
ReactorGame withOverlays(ReactorGame g) {
  for (final name in ['pause', 'gameOver', 'practiceOver']) {
    g.overlays.addEntry(name, (_, __) => const SizedBox());
  }
  return g;
}

/// 게임을 dt씩 돌리며, 정답 순간이면 [tapper]가 누른다.
void runGame(ReactorGame game, {required int Function() tapper, int maxSteps = 200000}) {
  for (var i = 0; i < maxSteps && game.phase != Phase.over; i++) {
    game.update(0.05);
    if (game.phase == Phase.playing && game.current.isTarget) {
      game.onPlayerTap(tapper());
    }
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('초성 추출', () {
    expect(ChoseongGame.choseong('고양이'), 'ㄱㅇㅇ');
    expect(ChoseongGame.choseong('떡볶이'), 'ㄸㅂㅇ');
  });

  test('모드 id가 겹치지 않는다', () {
    final ids = allModes.map((m) => m.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('모든 모드·모든 난이도에서 요청한 대로 정답/오답 문제를 만든다', () {
    final rnd = Random(42);
    for (final mode in allModes) {
      for (var d = 0; d < 4; d++) {
        final game = mode.create()..difficulty = d;
        for (var i = 0; i < 60; i++) {
          final want = rnd.nextBool();
          game.nextFrame(rnd, want);
          final seconds = game.frameSeconds;
          if (seconds == null) {
            expect(game.isTarget, want, reason: '${mode.id} d$d #$i');
          } else {
            var hit = false;
            for (var t = 0.0; t < seconds; t += 0.02) {
              game.update(0.02);
              if (game.isTarget) hit = true;
            }
            expect(hit, want, reason: '${mode.id} d$d #$i');
          }
        }
      }
    }
  });

  testWithGame<ReactorGame>(
    '4인 게임이 라운드를 모두 돌고 끝난다',
    () => withOverlays(ReactorGame(GameConfig(
      players: 4,
      difficulty: 2,
      pointsPerRound: 2,
      modes: allModes.take(6).toList(),
    ))),
    (game) async {
      var turn = 0;
      runGame(game, tapper: () => (turn++) % 4);
      expect(game.phase, Phase.over);
      expect(game.modeIndex, 5);
      // 라운드마다 2점(짧은 모드는 4점)이 나간다
      final expected = game.config.modes
          .map((m) => (m.create().isShort ? 4 : 2))
          .reduce((a, b) => a + b);
      expect(game.scores.reduce((a, b) => a + b), expected);
      expect(game.overlays.isActive('gameOver'), isTrue);
    },
  );

  testWithGame<ReactorGame>(
    '오답은 감점하고 버튼을 잠근다',
    () => withOverlays(ReactorGame(GameConfig(
      players: 2,
      difficulty: 1,
      pointsPerRound: 5,
      modes: [allModes.firstWhere((m) => m.id == 'stroop')],
    ))),
    (game) async {
      while (game.phase != Phase.playing) {
        game.update(0.05);
      }
      // 정답이 아닌 프레임이 될 때까지 진행
      while (game.current.isTarget) {
        game.update(0.05);
      }
      game.scores[0] = 3;
      game.onPlayerTap(0);
      expect(game.scores[0], 2);
      expect(game.buttons[0].lock, greaterThan(0));
      expect(game.wrong, 1);
    },
  );

  testWithGame<ReactorGame>(
    '1인 연습은 정해진 정답 수가 지나면 끝나고 반응 시간을 잰다',
    () => withOverlays(ReactorGame(GameConfig(
      players: 1,
      difficulty: 1,
      pointsPerRound: 2,
      modes: [...allModes],
      practiceTargets: 10,
    ))),
    (game) async {
      runGame(game, tapper: () => 0);
      expect(game.phase, Phase.over);
      expect(game.reactions.length + game.missed, greaterThanOrEqualTo(10));
      expect(game.overlays.isActive('practiceOver'), isTrue);
    },
  );

  testWithGame<ReactorGame>(
    '적응 모드: 앞서는 사람의 버튼이 작아진다',
    () => withOverlays(ReactorGame(GameConfig(
      players: 2,
      difficulty: 1,
      pointsPerRound: 50,
      modes: [allModes.first],
      adaptive: true,
    ))),
    (game) async {
      game.scores[0] = 5;
      game.update(0.01);
      expect(game.buttons[0].shrink, lessThan(1));
      expect(game.buttons[1].shrink, 1);
    },
  );

  testWidgets('메뉴 화면이 뜬다', (tester) async {
    await tester.pumpWidget(ReactionKingApp(settings: GameSettings()));
    expect(find.text('반응왕'), findsOneWidget);
    expect(find.text('빠른 게임'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('게임 방법'), 200);
    expect(find.text('1인 연습'), findsOneWidget);
  });

  testWidgets('빠른 게임을 누르면 게임 화면이 열린다', (tester) async {
    await tester.pumpWidget(ReactionKingApp(settings: GameSettings()));
    await tester.ensureVisible(find.text('빠른 게임'));
    await tester.tap(find.text('빠른 게임'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.byType(GameWidget<ReactorGame>), findsOneWidget);
  });
}
