import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reaction_king/game/minigames/modes.dart';
import 'package:reaction_king/game/reactor_game.dart';
import 'package:reaction_king/main.dart';

ReactorGame _game({required List<String> ids, int rounds = 0, int points = 2}) {
  return ReactorGame(GameConfig(
    players: 3,
    rounds: rounds,
    pointsPerMode: points,
    difficulty: 1,
    modes: allModes.where((m) => ids.contains(m.id)).toList(),
  ))
    // 게임 위젯 없이 돌리므로 결과 오버레이 자리만 등록해 둔다
    ..overlays.addEntry('gameOver', (_, __) => const SizedBox())
    ..startMatch();
}

/// 문제가 나오는 중이고 정답 여부가 [target]인 순간까지 진행한 뒤 [player]가 누른다.
void _tapWhen(ReactorGame g, int player, {required bool target}) {
  for (var i = 0; i < 20000; i++) {
    if (g.phase == Phase.playing &&
        g.current.accepting &&
        g.current.isTarget == target) {
      g.onPlayerTap(player);
      return;
    }
    g.advance(0.02);
  }
  fail('정답 여부가 $target 인 순간이 오지 않음');
}

void _advanceUntil(ReactorGame g, Phase phase) {
  for (var i = 0; i < 20000 && g.phase != phase; i++) {
    g.advance(0.02);
  }
  expect(g.phase, phase);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  group('진행 방식 (원본 규칙)', () {
    test('틀리면 −1이 되고 그 판이 멈춘 뒤 같은 모드로 다시 시작한다', () {
      final g = _game(ids: ['equation', 'dice']);
      final mode = g.currentMode.id;
      _tapWhen(g, 1, target: false);
      expect(g.scores, [0, -1, 0]); // 0 아래로도 내려간다
      expect(g.phase, Phase.result);
      g.onPlayerTap(0); // 결과 표시 중 터치는 무시
      expect(g.scores, [0, -1, 0]);
      _advanceUntil(g, Phase.ready);
      expect(g.currentMode.id, mode);
      expect(g.modeHits, 0);
    });

    test('모드당 정답 수를 채우면 다음 모드로 넘어간다', () {
      final g = _game(ids: ['equation', 'dice'], points: 2);
      expect(g.modeNeeded, 2);
      final first = g.currentMode.id;
      _tapWhen(g, 0, target: true);
      _advanceUntil(g, Phase.ready); // 1번째 정답 뒤에는 같은 모드
      expect(g.currentMode.id, first);
      _tapWhen(g, 2, target: true);
      _advanceUntil(g, Phase.switching);
      _advanceUntil(g, Phase.intro);
      expect(g.modeIndex, 1);
      expect(g.currentMode.id, isNot(first));
      expect(g.scores, [1, 0, 1]);
    });

    test('빠른 모드는 정답이 1번 더 필요하다', () {
      final g = _game(ids: ['stroop'], points: 2);
      expect(g.currentMode.quick, isTrue);
      expect(g.modeNeeded, 3);
    });

    test('게임 수만큼 모드를 돌면 끝나고 최고점이 이긴다', () {
      final g = _game(ids: ['equation', 'dice', 'flag'], rounds: 2, points: 1);
      expect(g.playlist.length, 2);
      _tapWhen(g, 2, target: true);
      _advanceUntil(g, Phase.intro);
      _tapWhen(g, 2, target: true);
      _advanceUntil(g, Phase.over);
      expect(g.winners, [2]);
    });

    test('한 모드가 너무 길면 시간 제한으로 넘어간다', () {
      final g = _game(ids: ['equation', 'dice'], points: 3);
      // 아무도 정답을 못 맞히고 실수만 하다가 25초가 지나면 넘어간다
      while (g.modeTime <= Timing.modeHardLimit) {
        _tapWhen(g, 0, target: false);
        _advanceUntil(g, g.modeTime > Timing.modeHardLimit ? Phase.switching : Phase.ready);
      }
      _advanceUntil(g, Phase.intro);
      expect(g.modeIndex, 1);
    });
  });

  testWidgets('메뉴 화면이 뜬다', (tester) async {
    await tester.pumpWidget(const ReactionKingApp());
    expect(find.text('반응왕'), findsOneWidget);
    // 테스트 화면(800x600)에서는 시작 버튼이 아래쪽에 있어 스크롤해야 보인다
    await tester.scrollUntilVisible(find.text('시작'), 200);
    expect(find.text('시작'), findsOneWidget);
  });
}
