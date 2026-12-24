import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../application/shooter_notifier.dart';
import '../../game_engine/rules/mode_rules.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';

/// Shared layout for the three stand-alone modes.
class _ModeEntry extends ConsumerWidget {
  const _ModeEntry({required this.mode, required this.background, required this.icon, required this.actions});
  final GameMode mode;
  final String background, icon;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), key = mode == GameMode.colorRush ? 'rush' : mode.name, best = ref.watch(saveProvider.select((s) => s.best(mode.name)));
    return GameScaffold(
      background: 'assets/images/backgrounds/background_$background.webp', title: t(key),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Bobbing(child: GameIcon(icon, size: 120)),
            const SizedBox(height: 14),
            GamePanel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(t('${key}_body'), textAlign: TextAlign.center, style: context.bodyStyle),
                const SizedBox(height: 10),
                Text('${t('best_score')}: $best', textAlign: TextAlign.center, style: context.titleStyle.copyWith(color: context.colors.accent)),
              ]),
            ),
            const SizedBox(height: 18),
            ...actions,
            const SizedBox(height: 8),
            GameButton(t('leaderboard'), icon: 'leaderboard', color: Palette.violet, onTap: () => context.push('/leaderboard?mode=${mode.name}')),
          ]),
        ),
      ),
    );
  }
}

class ClassicEntryScreen extends ConsumerWidget {
  const ClassicEntryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    const colors = [Palette.teal, Palette.tangerine, Palette.pink];
    return _ModeEntry(mode: GameMode.classic, background: 'classic', icon: 'classic', actions: [
      for (final d in Difficulty.values) ...[
        GameButton(t('difficulty_${d.name}'), color: colors[d.index], onTap: () => context.push(PlayRequest.classic(d).location)),
        Padding(padding: const EdgeInsets.only(bottom: 8, top: 2), child: Text(t('classic_${d.name}'), style: Type.onDark.copyWith(fontSize: 14))),
      ],
    ]);
  }
}

class ArcadeEntryScreen extends ConsumerWidget {
  const ArcadeEntryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => _ModeEntry(mode: GameMode.arcade, background: 'arcade', icon: 'arcade', actions: [
        GameButton(ref.watch(stringsProvider)('play'), icon: 'play', onTap: () => context.push(const PlayRequest.arcade().location)),
      ]);
}

class RushEntryScreen extends ConsumerWidget {
  const RushEntryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => _ModeEntry(mode: GameMode.colorRush, background: 'color_rush', icon: 'rush', actions: [
        GameButton(ref.watch(stringsProvider)('play'), icon: 'play', onTap: () => context.push('/rush/play')),
      ]);
}
