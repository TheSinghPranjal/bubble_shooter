import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../core/audio/audio_service.dart';
import '../../data/models/content.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../../shared/widgets/popup.dart';

class DailyScreen extends ConsumerWidget {
  const DailyScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), save = ref.watch(saveProvider), n = ref.read(saveProvider.notifier), days = ref.watch(contentProvider).dailyRewards;
    final can = n.canClaimDaily, today = n.dailyIndex(can ? n.nextStreak : save.dailyStreak.clamp(1, 1 << 30));
    void claim() {
      final r = n.claimDaily();
      if (r == null) return;
      ref.read(audioProvider).play(Sfx.dailyReward);
      showGameDialog<void>(context, builder: (_) => RewardPopup(r));
    }

    Widget card(int i, {double height = 128}) => DailyRewardCard(day: i + 1, reward: days[i], claimed: can ? i < today : i <= today, isToday: can && i == today, height: height);
    return GameScaffold(
      background: 'assets/images/backgrounds/background_daily.webp', title: t('daily_rewards'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          GamePanel(child: Row(children: [
            Image.asset(img('rewards/chest'), width: 64, excludeFromSemantics: true), const SizedBox(width: 14),
            Expanded(child: Text(t('streak_days', {'n': can ? n.nextStreak - 1 : save.dailyStreak}), style: context.strongStyle.copyWith(fontSize: 18))),
          ])),
          const SizedBox(height: 14),
          for (final row in [[0, 1, 2], [3, 4, 5]]) Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [for (final i in row) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: card(i)))])),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: card(6, height: 140)),
          const SizedBox(height: 18),
          GameButton(t(can ? 'claim' : 'come_back'), icon: can ? 'daily' : 'check', onTap: can ? claim : null),
          const SizedBox(height: 8),
          GameButton(t('missions'), icon: 'missions', color: Palette.violet, onTap: () => context.push('/missions')),
        ]),
      ),
    );
  }
}

class RewardContents extends StatelessWidget {
  const RewardContents(this.r, {super.key, this.size = 40});
  final DailyReward r;
  final double size;
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (r.coins > 0) Column(children: [Image.asset(img('ui/coin'), width: size, excludeFromSemantics: true), Text('${r.coins}', style: context.strongStyle)]),
        if (r.coins > 0 && r.booster != null) const SizedBox(width: 16),
        if (r.booster != null)
          Consumer(builder: (_, ref, _) => Column(children: [Image.asset(ref.watch(contentProvider).boosters[r.booster]!.image, width: size, excludeFromSemantics: true), Text('×${r.count}', style: context.strongStyle)])),
      ]);
}

class DailyRewardCard extends ConsumerWidget {
  const DailyRewardCard({super.key, required this.day, required this.reward, required this.claimed, required this.isToday, required this.height});
  final int day;
  final DailyReward reward;
  final bool claimed, isToday;
  final double height;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
        height: height, width: double.infinity, padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: isToday ? context.colors.highlight : claimed ? context.colors.done : context.colors.surface, borderRadius: BorderRadius.circular(20),
            border: Border.all(color: isToday ? Palette.tangerine : context.colors.outline, width: isToday ? 4 : 2.5)),
        child: Stack(children: [
          Center(child: FittedBox(child: Column(children: [Text(ref.watch(stringsProvider)('day', {'n': day}), style: context.labelStyle), RewardContents(reward)]))),
          if (claimed) Positioned(right: 0, top: 0, child: Container(padding: const EdgeInsets.all(3), decoration: const BoxDecoration(color: Palette.teal, shape: BoxShape.circle), child: const GameIcon('check', size: 18))),
        ]),
      );
}

class RewardPopup extends ConsumerWidget {
  const RewardPopup(this.r, {super.key});
  final DailyReward r;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    return DialogPanel(title: t('reward'), mascot: 'pip_cheer', children: [
      Center(child: Image.asset(img('rewards/gift'), width: 110, excludeFromSemantics: true)),
      const SizedBox(height: 12),
      RewardContents(r, size: 64),
      const SizedBox(height: 16),
      PopupButton(t('collect'), icon: 'check', onTap: () => Navigator.of(context).pop()),
    ]);
  }
}
