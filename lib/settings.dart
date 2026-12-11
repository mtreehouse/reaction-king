import 'package:shared_preferences/shared_preferences.dart';

import 'game/minigames/modes.dart';

/// 난이도 이름 (원본처럼 점점 강하게)
const difficultyNames = ['쉬움?', '보통.', '어려움!', '미친!!'];

/// 라운드당 점수 선택지 (원본과 같은 값)
const pointsChoices = [1, 2, 5, 10, 23, 42, 666, 1000000];

String pointsLabel(int p) => p == 1000000 ? '백만!' : '$p점';

/// 앱 전체 설정. 바꾸면 기기에 저장된다.
class GameSettings {
  int players = 4; // 2~4
  int difficulty = 1; // 0~3
  int pointsPerRound = 2; // 모드가 바뀌기 전까지 필요한 정답 수
  Set<String> modes = allModes.map((m) => m.id).toSet();

  bool fastFeedback = false; // 대기 시간 줄이기
  bool randomOrder = true; // 모드 순서 무작위
  bool longerShortModes = true; // 단순 반응 모드는 정답 1번 더 (원본 doublequick)
  bool countLosses = false; // 오답도 라운드 진행에 포함
  bool vibrate = true;
  bool pauseButton = true; // 일시정지(건너뛰기·이어하기)
  bool adaptive = false; // 2인 전용: 앞서가는 사람 버튼이 작아짐

  static const _k = 'settings.';

  static Future<GameSettings> load() async {
    final p = await SharedPreferences.getInstance();
    final s = GameSettings();
    s.players = p.getInt('${_k}players') ?? s.players;
    s.difficulty = p.getInt('${_k}difficulty') ?? s.difficulty;
    s.pointsPerRound = p.getInt('${_k}points') ?? s.pointsPerRound;
    final saved = p.getStringList('${_k}modes');
    if (saved != null) {
      final valid = allModes.map((m) => m.id).toSet();
      final kept = saved.where(valid.contains).toSet();
      if (kept.isNotEmpty) s.modes = kept;
    }
    s.fastFeedback = p.getBool('${_k}fast') ?? s.fastFeedback;
    s.randomOrder = p.getBool('${_k}random') ?? s.randomOrder;
    s.longerShortModes = p.getBool('${_k}longShort') ?? s.longerShortModes;
    s.countLosses = p.getBool('${_k}countLosses') ?? s.countLosses;
    s.vibrate = p.getBool('${_k}vibrate') ?? s.vibrate;
    s.pauseButton = p.getBool('${_k}pause') ?? s.pauseButton;
    s.adaptive = p.getBool('${_k}adaptive') ?? s.adaptive;
    return s;
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('${_k}players', players);
    await p.setInt('${_k}difficulty', difficulty);
    await p.setInt('${_k}points', pointsPerRound);
    await p.setStringList('${_k}modes', modes.toList());
    await p.setBool('${_k}fast', fastFeedback);
    await p.setBool('${_k}random', randomOrder);
    await p.setBool('${_k}longShort', longerShortModes);
    await p.setBool('${_k}countLosses', countLosses);
    await p.setBool('${_k}vibrate', vibrate);
    await p.setBool('${_k}pause', pauseButton);
    await p.setBool('${_k}adaptive', adaptive);
  }
}

/// 1인 연습 기록
class PracticeRecord {
  PracticeRecord({
    required this.difficulty,
    required this.avgMs,
    required this.missed,
    required this.wrong,
    required this.date,
  });

  final int difficulty;
  final int avgMs;
  final int missed;
  final int wrong;
  final DateTime date;

  /// 순위 점수: 평균 반응 시간 + 실수마다 0.3초 벌점 (낮을수록 좋음)
  int get score => avgMs + (missed + wrong) * 300;

  String encode() =>
      '$difficulty|$avgMs|$missed|$wrong|${date.millisecondsSinceEpoch}';

  static PracticeRecord? decode(String s) {
    final p = s.split('|');
    if (p.length != 5) return null;
    final v = p.map(int.tryParse).toList();
    if (v.contains(null)) return null;
    return PracticeRecord(
      difficulty: v[0]!,
      avgMs: v[1]!,
      missed: v[2]!,
      wrong: v[3]!,
      date: DateTime.fromMillisecondsSinceEpoch(v[4]!),
    );
  }

  static const _key = 'practice.records';

  static Future<List<PracticeRecord>> loadAll() async {
    final p = await SharedPreferences.getInstance();
    return (p.getStringList(_key) ?? [])
        .map(decode)
        .whereType<PracticeRecord>()
        .toList();
  }

  /// 저장하고, 이 난이도에서 몇 등인지 돌려준다 (1부터).
  static Future<int> add(PracticeRecord r) async {
    final all = await loadAll()..add(r);
    // 난이도별 상위 10개만 남긴다
    final kept = <PracticeRecord>[];
    for (var d = 0; d < 4; d++) {
      final list = all.where((e) => e.difficulty == d).toList()
        ..sort((a, b) => a.score.compareTo(b.score));
      kept.addAll(list.take(10));
    }
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_key, kept.map((e) => e.encode()).toList());
    final same = all.where((e) => e.difficulty == r.difficulty).toList()
      ..sort((a, b) => a.score.compareTo(b.score));
    return same.indexOf(r) + 1;
  }
}
