import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../core/audio/audio_service.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';

/// One claimable goal; missions, achievements and event tiers share it.
class GoalTile extends ConsumerWidget {
  const GoalTile({super.key, required this.title, required this.current, required this.target, required this.coins, required this.claimed, required this.onClaim, this.image = 'rewards/medal'});
  final String title, image;
  final int current, target, coins;
  final bool claimed;

  /// Null until the goal is reached.
  final VoidCallback? onClaim;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), shown = current.clamp(0, target);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GamePanel(
        padding: const EdgeInsets.all(12), color: claimed ? context.colors.done : null,
        child: Row(children: [
          Image.asset(img(image), width: 46, excludeFromSemantics: true),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: context.strongStyle),
            const SizedBox(height: 5),
            GameProgressBar(target == 0 ? 0 : shown / target),
            Text('$shown / $target', style: context.labelStyle),
          ])),
          const SizedBox(width: 12),
          SizedBox(
            width: 92,
            child: claimed
                ? const Center(child: GameIcon('check', color: Palette.teal, size: 36))
                : onClaim == null
                    ? Center(child: CoinAmount(coins))
                    : GameButton(t('claim'), height: 48, onTap: () {
                        onClaim!();
                        ref.read(audioProvider).play(Sfx.coin);
                      }),
          ),
        ]),
      ),
    );
  }
}

class MissionsScreen extends ConsumerWidget {
  const MissionsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(saveProvider);
    final t = ref.watch(stringsProvider), n = ref.read(saveProvider.notifier), p = n.missions;
    return GameScaffold(
      background: 'assets/images/backgrounds/background_daily.webp', title: t('missions'),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        for (final m in ref.watch(contentProvider).missionsFor(n.today))
          GoalTile(title: t('goal_${m.metric}', {'n': m.target}), current: p.counters[m.metric] ?? 0, target: m.target, coins: m.coins, claimed: p.claimed.contains(m.id), image: 'rewards/gift', onClaim: n.canClaimMission(m) ? () => n.claimMission(m) : null),
        Text(t('missions_reset'), textAlign: TextAlign.center, style: context.strongStyle),
      ]),
    );
  }
}

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final save = ref.watch(saveProvider), t = ref.watch(stringsProvider), n = ref.read(saveProvider.notifier);
    int rank(g) => n.canClaimAchievement(g) ? 0 : save.achievements.contains(g.id) ? 2 : 1;
    final goals = [...ref.watch(contentProvider).achievements]..sort((a, b) => rank(a).compareTo(rank(b)));
    return GameScaffold(
      background: 'assets/images/backgrounds/background_achievements.webp', title: t('achievements'),
      child: ListView.builder(
        padding: const EdgeInsets.all(16), itemCount: goals.length,
        itemBuilder: (_, i) {
          final g = goals[i];
          return GoalTile(title: t('goal_${g.metric}', {'n': g.target}), current: n.metric(g.metric), target: g.target, coins: g.coins, claimed: save.achievements.contains(g.id), onClaim: n.canClaimAchievement(g) ? () => n.claimAchievement(g) : null);
        },
      ),
    );
  }
}

class EventScreen extends ConsumerWidget {
  const EventScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(saveProvider);
    final t = ref.watch(stringsProvider), n = ref.read(saveProvider.notifier), e = ref.watch(contentProvider).eventFor(n.week), p = n.event;
    // Weeks end on Sunday night, local time.
    final left = 7 - (n.today + 3) % 7;
    return GameScaffold(
      background: 'assets/images/backgrounds/background_result.webp', title: t('event'),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        GamePanel(child: Column(children: [
          Image.asset(img('illustrations/pip_cheer'), width: 120, excludeFromSemantics: true),
          Text(t('event_${e.id}'), textAlign: TextAlign.center, style: context.titleStyle),
          Text(t('event_left', {'n': left}), style: context.labelStyle),
        ])),
        const SizedBox(height: 14),
        for (final (i, tier) in e.tiers.indexed)
          GoalTile(title: t('goal_${e.metric}', {'n': tier.target}), current: p.counters[e.metric] ?? 0, target: tier.target, coins: tier.coins, claimed: p.claimed.contains('${e.id}_$i'), image: 'rewards/chest', onClaim: n.canClaimTier(e, i) ? () => n.claimTier(e, i) : null),
      ]),
    );
  }
}
