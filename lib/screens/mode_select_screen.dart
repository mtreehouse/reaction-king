import 'package:flutter/material.dart';

import '../game/minigames/modes.dart';
import '../settings.dart';
import '../theme.dart';
import 'common.dart';

/// 플레이할 모드를 고르는 화면 (전체 선택 / 선택 해제 / 완료)
class ModeSelectScreen extends StatefulWidget {
  const ModeSelectScreen({super.key, required this.settings});
  final GameSettings settings;

  @override
  State<ModeSelectScreen> createState() => _ModeSelectScreenState();
}

class _ModeSelectScreenState extends State<ModeSelectScreen> {
  late final Set<String> _selected = {...widget.settings.modes};

  void _done() {
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('적어도 한 개는 선택해 주세요!')));
      return;
    }
    widget.settings.modes = {..._selected};
    widget.settings.save();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PlainScaffold(
      title: '모드 선택 (${_selected.length}/${allModes.length})',
      body: ListView(
        children: [
          for (final cat in ModeCategory.values) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(cat.label,
                  style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w800)),
            ),
            for (final m in allModes.where((m) => m.category == cat))
              CheckboxListTile(
                title:
                    Text(m.name, style: const TextStyle(color: AppColors.text)),
                subtitle: Text(m.create().hint,
                    style: const TextStyle(color: AppColors.muted)),
                value: _selected.contains(m.id),
                onChanged: (on) => setState(() {
                  on == true ? _selected.add(m.id) : _selected.remove(m.id);
                }),
              ),
          ],
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(
                    () => _selected.addAll(allModes.map((m) => m.id))),
                child: const Text('전체 선택'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(_selected.clear),
                child: const Text('선택 해제'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(onPressed: _done, child: const Text('완료')),
            ),
          ],
        ),
      ),
    );
  }
}
