import 'package:flutter/material.dart';

import '../settings.dart';
import '../theme.dart';
import 'common.dart';

/// 1인 연습 최고 기록 (난이도별 상위 10개, 기기에 저장)
class HighscoreScreen extends StatefulWidget {
  const HighscoreScreen({super.key});

  @override
  State<HighscoreScreen> createState() => _HighscoreScreenState();
}

class _HighscoreScreenState extends State<HighscoreScreen> {
  List<PracticeRecord>? _records;
  int _difficulty = 1;

  @override
  void initState() {
    super.initState();
    PracticeRecord.loadAll().then((r) {
      if (mounted) setState(() => _records = r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = (_records ?? [])
        .where((r) => r.difficulty == _difficulty)
        .toList()
      ..sort((a, b) => a.score.compareTo(b.score));
    return PlainScaffold(
      title: '최고 기록',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              children: [
                for (var d = 0; d < 4; d++)
                  ChoiceChip(
                    label: Text(difficultyNames[d]),
                    selected: _difficulty == d,
                    onSelected: (_) => setState(() => _difficulty = d),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _records == null
                ? const Center(child: CircularProgressIndicator())
                : list.isEmpty
                    ? const Center(
                        child: Text('아직 기록이 없어요.\n1인 연습을 해 보세요!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.muted)))
                    : ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (_, i) {
                          final r = list[i];
                          final d = r.date;
                          return ListTile(
                            leading: Text('${i + 1}',
                                style: const TextStyle(
                                    color: AppColors.text,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900)),
                            title: Text(
                                '평균 ${(r.avgMs / 1000).toStringAsFixed(2)}초 · 놓침 ${r.missed} · 오답 ${r.wrong}',
                                style: const TextStyle(color: AppColors.text)),
                            subtitle: Text(
                                '${d.year}.${d.month}.${d.day}  ·  점수 ${r.score}',
                                style:
                                    const TextStyle(color: AppColors.muted)),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
