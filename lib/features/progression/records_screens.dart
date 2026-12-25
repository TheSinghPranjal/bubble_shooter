import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../game_engine/rules/mode_rules.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';

/// Row of choices where one is active.
class Tabs<T> extends StatelessWidget {
  const Tabs({super.key, required this.values, required this.selected, required this.label, required this.onSelect});
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final void Function(T) onSelect;
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final v in values)
          Expanded(
            child: Semantics(
              selected: v == selected,
              child: Pressable(
                onTap: () => onSelect(v), label: label(v),
                builder: (_, _) => Container(
                  height: 48, margin: const EdgeInsets.all(3), padding: const EdgeInsets.symmetric(horizontal: 6), alignment: Alignment.center,
                  decoration: BoxDecoration(color: v == selected ? Palette.tangerine : Palette.violet, borderRadius: BorderRadius.circular(16), border: Border.all(color: v == selected ? Palette.white : Palette.ink, width: 2.5)),
                  child: ExcludeSemantics(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label(v), style: Type.onDark))),
                ),
              ),
            ),
          ),
      ]);
}

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key, this.initial = GameMode.classic});
  final GameMode initial;
  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  late GameMode _mode = widget.initial;
  @override
  Widget build(BuildContext context) {
    final t = ref.watch(stringsProvider), entries = ref.watch(saveProvider).boards[_mode.name] ?? const [];
    String date(int day) {
      final d = DateTime.fromMillisecondsSinceEpoch(day * 86400000, isUtc: true);
      return '${d.day}/${d.month}/${d.year}';
    }

    return GameScaffold(
      background: 'assets/images/backgrounds/background_achievements.webp', title: t('leaderboard'),
      child: Column(children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: Tabs(
          values: const [GameMode.classic, GameMode.arcade, GameMode.colorRush, GameMode.daily], selected: _mode,
          label: (m) => t(m == GameMode.colorRush ? 'rush' : m == GameMode.daily ? 'daily' : m.name), onSelect: (m) => setState(() => _mode = m),
        )),
        Expanded(
          child: entries.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: GamePanel(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset(img('illustrations/pip_happy'), width: 120, excludeFromSemantics: true), const SizedBox(height: 8), Text(t('no_scores'), textAlign: TextAlign.center, style: context.strongStyle),
                ]))))
              : ListView.builder(
                  padding: const EdgeInsets.all(16), itemCount: entries.length,
                  itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(bottom: 8), child: GamePanel(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), color: i == 0 ? context.colors.highlight : null,
                    child: Row(children: [
                      SizedBox(width: 44, child: Text('${i + 1}', style: context.titleStyle.copyWith(color: context.colors.accent))),
                      Expanded(child: Text('${entries[i].score}', style: context.titleStyle)),
                      Text(date(entries[i].day), style: context.labelStyle),
                    ]),
                  )),
                ),
        ),
        Padding(padding: const EdgeInsets.all(12), child: Text(t('local_scores'), textAlign: TextAlign.center, style: Type.onDark.copyWith(fontSize: 14))),
      ]),
    );
  }
}
