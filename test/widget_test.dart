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
    if (game.canStart) game.onBoardTap(); // 설명 화면은 눌러야 시작
    if (game.phase == Phase.playing &&
        game.current.accepting &&
        game.current.isTarget) {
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

  test('모든 모드가 난이도마다 오답으로 시작해 20초 안에 정답 순간을 만든다', () {
    for (final mode in allModes) {
      for (var d = 0; d < 4; d++) {
        final rnd = Random(42 + d);
        for (var round = 0; round < 3; round++) {
          final game = mode.create()..difficulty = d;
          game.init(rnd);
          game.startRound(rnd);
          expect(game.isTarget, isFalse,
              reason: '${mode.id} 난이도 $d: 시작하자마자 정답');
          var hit = false;
          var miss = false;
          for (var t = 0.0; t < 20 && !hit; t += 0.02) {
            game.update(0.02, rnd);
            if (!game.accepting) continue;
            if (game.isTarget) {
              hit = true;
            } else {
              miss = true;
            }
          }
          expect(hit, isTrue, reason: '${mode.id} 난이도 $d: 정답 순간이 안 옴');
          expect(miss, isTrue, reason: '${mode.id} 난이도 $d: 오답 순간이 없음');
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
      // 라운드마다 정답이 최소 3번 나와야 넘어가므로 (설정 2점, 빠른 모드 +1 → 모두 3)
      // 정답마다 바로 누르면 라운드당 정확히 3점이 나간다.
      expect(game.scores.reduce((a, b) => a + b), 3 * game.config.modes.length);
      expect(game.overlays.isActive('gameOver'), isTrue);
    },
  );

  testWithGame<ReactorGame>(
    '오답은 −1(0 아래로도)이고 그 판이 멈춘 뒤 같은 모드로 다시 시작한다',
    () => withOverlays(ReactorGame(GameConfig(
      players: 2,
      difficulty: 1,
      pointsPerRound: 5,
      modes: [allModes.firstWhere((m) => m.id == 'stroop')],
    ))),
    (game) async {
      expect(game.phase, Phase.intro);
      for (var i = 0; i < 200; i++) {
        game.update(0.02);
      }
      expect(game.phase, Phase.intro); // 누르기 전에는 시작하지 않는다
      game.onPlayerTap(0); // 버튼을 눌러도 시작
      expect(game.phase, Phase.ready);
      while (!(game.phase == Phase.playing &&
          game.current.accepting &&
          !game.current.isTarget)) {
        game.update(0.02);
      }
      game.onPlayerTap(1);
      expect(game.scores, [0, -1]);
      expect(game.wrong, 1);
      expect(game.phase, Phase.result);
      game.onPlayerTap(0); // 결과 표시 중 터치는 무시
      expect(game.scores, [0, -1]);
      while (game.phase == Phase.result) {
        game.update(0.05);
      }
      expect(game.phase, Phase.ready);
      expect(game.modeIndex, 0);
      expect(game.roundProgress, 0);
    },
  );

  testWithGame<ReactorGame>(
    '라운드 정답 수(최소 3번)를 채우면 다음 모드로 넘어간다',
    () => withOverlays(ReactorGame(GameConfig(
      players: 2,
      difficulty: 1,
      pointsPerRound: 2,
      modes: [
        allModes.firstWhere((m) => m.id == 'equation'),
        allModes.firstWhere((m) => m.id == 'stroop'),
      ],
    ))),
    (game) async {
      expect(game.roundTarget, 3); // 설정 2번이어도 최소 3번
      var taps = 0;
      while (game.modeIndex == 0) {
        game.update(0.02);
        if (game.canStart) game.onBoardTap();
        if (game.phase == Phase.playing &&
            game.current.accepting &&
            game.current.isTarget) {
          game.onPlayerTap(taps++ % 2);
        }
      }
      expect(taps, 3);
      expect(game.currentMode.id, 'stroop');
      expect(game.roundTarget, 3); // 빠른 모드도 2+1 = 3
    },
  );

  testWithGame<ReactorGame>(
    '정답이 3번 나오기 전에는 시간이 지나도 다음 모드로 넘어가지 않는다',
    () => withOverlays(ReactorGame(GameConfig(
      players: 2,
      difficulty: 1,
      pointsPerRound: 1,
      modes: [
        allModes.firstWhere((m) => m.id == 'equation'),
        allModes.firstWhere((m) => m.id == 'dice'),
      ],
    ))),
    (game) async {
      var correct = 0;
      // 60초 동안 정답 2번까지만 누르고 나머지 정답은 흘려보낸다
      for (var i = 0; i < 3000; i++) {
        game.update(0.02);
        if (game.canStart) game.onBoardTap();
        if (correct < 2 &&
            game.phase == Phase.playing &&
            game.current.accepting &&
            game.current.isTarget) {
          game.onPlayerTap(0);
          correct++;
        }
      }
      expect(correct, 2);
      expect(game.modeIndex, 0);
      expect(game.phase, isNot(Phase.roundEnd));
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
