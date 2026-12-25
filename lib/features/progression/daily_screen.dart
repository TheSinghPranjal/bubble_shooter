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

    final done = can ? today : today + 1;
    Widget card(int i) => DailyRewardCard(day: i + 1, reward: days[i], claimed: i < done, isToday: can && i == today);
    return GameScaffold(
      background: 'assets/images/backgrounds/background_achievements.webp', title: t('daily_rewards'),
      banner: RibbonBanner(t('daily_rewards'), art: 'rewards/chest', side: 'ui/coin_heap', leaves: true),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        child: Column(children: [
          _StreakPanel(t('streak_days', {'n': can ? n.nextStreak - 1 : save.dailyStreak}), done: done),
          const SizedBox(height: 11),
          for (final row in const [[0, 1, 2], [3, 4, 5]])
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(children: [for (final i in row) ...[if (i % 3 > 0) const SizedBox(width: 9), Expanded(child: card(i))]]),
            ),
          const SizedBox(height: 14),
          _GrandCard(day: 7, reward: days[6], claimed: done > 6, isToday: can && today == 6),
          const SizedBox(height: 12),
          PopupButton(t(can ? 'claim' : 'come_back'), icon: can ? 'daily' : 'check', tone: can ? PopupTone.primary : PopupTone.violet, onTap: can ? claim : null),
          const SizedBox(height: 4),
          PopupButton(t('missions'), icon: 'missions', tone: PopupTone.royal, onTap: () => context.push('/missions')),
        ]),
      ),
    );
  }
}

const _edge = Color(0xFF4A1D9E);
List<Color> _paper(BuildContext context) => context.colors.backdrop != null ? [context.colors.surface, context.colors.inset] : const [Color(0xFFFFF6E6), Color(0xFFFFDDBB)];

class _Tick extends StatelessWidget {
  const _Tick({this.size = 26, this.color = const Color(0xFF1FA81A)});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size, alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color, border: Border.all(color: Palette.white, width: 2), boxShadow: const [BoxShadow(color: Color(0x59140A3A), offset: Offset(0, 2), blurRadius: 3)]),
        child: GameIcon('check', size: size * .62),
      );
}

/// The week so far: a dot for each of six days and the gift of the seventh.
class _StreakPanel extends StatelessWidget {
  const _StreakPanel(this.text, {required this.done});
  final String text;
  final int done;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 9, 14, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22), border: Border.all(color: _edge, width: 2.5),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _paper(context)),
          boxShadow: const [BoxShadow(color: _edge, offset: Offset(0, 3)), BoxShadow(color: Color(0x40140A3A), offset: Offset(0, 8), blurRadius: 10)],
        ),
        child: Row(children: [
          Image.asset(img('ui/dock_challenge'), width: 46, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: context.strongStyle.copyWith(fontSize: 18, height: 1.2)),
            const SizedBox(height: 5),
            SizedBox(
              height: 24,
              child: Row(children: [
                for (var i = 0; i < 6; i++) ...[
                  if (i < done) const _Tick(size: 22, color: Color(0xFFFFA81A)) else Container(width: 16, height: 16, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFB9B2DA), border: Border.all(color: const Color(0xFF8A82B8), width: 2))),
                  Expanded(child: Container(height: 3, color: i + 1 < done ? const Color(0xFFFFA81A) : const Color(0xFFB9B2DA))),
                ],
              ]),
            ),
          ])),
          SizedBox.square(
            dimension: 52,
            child: Stack(clipBehavior: Clip.none, children: [
              const Positioned(left: -14, right: -14, top: -14, bottom: -14, child: LightRays(color: Color(0x80FFD95C))),
              Image.asset(img('rewards/gift'), excludeFromSemantics: true, filterQuality: FilterQuality.medium),
              if (done > 6) const Positioned(right: -4, top: -4, child: _Tick(size: 22)),
            ]),
          ),
        ]),
      );
}

/// Picture of a prize over its amount.
class _Prize extends StatelessWidget {
  const _Prize(this.image, this.amount, this.size);
  final String image, amount;
  final double size;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset(image, width: size * 1.2, height: size, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
        SizedBox(height: size * .05),
        Container(
          constraints: BoxConstraints(minWidth: size * 1.25), padding: EdgeInsets.symmetric(horizontal: size * .22), alignment: Alignment.center, height: size * .46,
          decoration: BoxDecoration(color: context.colors.backdrop != null ? const Color(0x33FFFFFF) : const Color(0xB3FFFFFF), borderRadius: BorderRadius.circular(size)),
          child: Text(amount, style: context.strongStyle.copyWith(fontSize: size * .37, height: 1.1, fontVariations: const [FontVariation('wght', 800)])),
        ),
      ]);
}

class RewardContents extends ConsumerWidget {
  const RewardContents(this.r, {super.key, this.size = 50, this.divided = false});
  final DailyReward r;
  final double size;
  final bool divided;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (r.coins > 0) IntrinsicWidth(child: _Prize(img('ui/popup_coins'), grouped(r.coins), size)),
        if (r.coins > 0 && r.booster != null) divided ? Container(width: 1.5, height: size * 1.3, margin: const EdgeInsets.symmetric(horizontal: 24), color: const Color(0x80C87A00)) : const SizedBox(width: 16),
        if (r.booster != null) IntrinsicWidth(child: _Prize(ref.watch(contentProvider).boosters[r.booster]!.image, '×${r.count}', size)),
      ]);
}

/// One of the first six days: violet ahead, golden when it can be claimed, green once claimed.
class DailyRewardCard extends ConsumerWidget {
  const DailyRewardCard({super.key, required this.day, required this.reward, required this.claimed, required this.isToday});
  final int day;
  final DailyReward reward;
  final bool claimed, isToday;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = context.colors.backdrop != null;
    final (edge, head, glow) = claimed
        ? (const Color(0xFF0C7A2A), const Color(0xFF109A34), const Color(0x99B8FF6A))
        : isToday ? (const Color(0xFFE07A00), const Color(0xFFF58A10), const Color(0xE6FFE94D)) : (_edge, const Color(0xFF7228CC), const Color(0x40140A3A));
    final fill = claimed ? (dark ? [context.colors.done, context.colors.done] : const [Color(0xFFD9FF9A), Color(0xFF9BE25A)]) : isToday && !dark ? const [Color(0xFFFFFBE0), Color(0xFFFFE07A)] : _paper(context);
    return Stack(clipBehavior: Clip.none, children: [
      Container(
        height: 118, padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(color: edge, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 3)), BoxShadow(color: glow, blurRadius: 10, spreadRadius: claimed || isToday ? 2 : 0)]),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(17.5), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fill)),
          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(17.5), border: Border.all(color: const Color(0xB3FFFFFF), width: 1.5)),
          child: Column(children: [
            Container(height: 29, width: double.infinity, alignment: Alignment.center, color: head, child: Text(ref.watch(stringsProvider)('day', {'n': day}), style: Type.onDark.copyWith(fontSize: 16, height: 1.1))),
            Expanded(
              child: Stack(alignment: Alignment.center, children: [
                const Positioned.fill(child: LightRays(color: Color(0x73FFF3A0))),
                Padding(padding: const EdgeInsets.fromLTRB(4, 3, 4, 5), child: FittedBox(fit: BoxFit.scaleDown, child: RewardContents(reward))),
              ]),
            ),
          ]),
        ),
      ),
      if (claimed) const Positioned(right: -5, top: -5, child: _Tick()),
    ]);
  }
}

/// The seventh day, crowned.
class _GrandCard extends ConsumerWidget {
  const _GrandCard({required this.day, required this.reward, required this.claimed, required this.isToday});
  final int day;
  final DailyReward reward;
  final bool claimed, isToday;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = context.colors.backdrop != null;
    final fill = claimed ? (dark ? [context.colors.done, context.colors.done] : const [Color(0xFFE4FFB0), Color(0xFFA8E86A)]) : dark ? [context.colors.highlight, context.colors.surface] : const [Color(0xFFFFF6C0), Color(0xFFFFD75A)];
    Widget laurel(bool flip) => Transform.flip(flipX: flip, child: Transform.rotate(angle: .3, child: Image.asset(img('ui/popup_laurel'), height: 38, excludeFromSemantics: true, filterQuality: FilterQuality.medium)));
    return Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
      Container(
        height: 124, width: double.infinity, padding: const EdgeInsets.fromLTRB(3, 3, 3, 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFC21A), Color(0xFFE87A00)]),
          boxShadow: [BoxShadow(color: isToday ? const Color(0xFFFFF27A) : const Color(0xB3FFE94D), blurRadius: isToday ? 20 : 11, spreadRadius: isToday ? 4 : 1)],
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(21), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fill)),
          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(21), border: Border.all(color: const Color(0xCCFFFFFF), width: 1.5)),
          child: Stack(alignment: Alignment.center, children: [
            const Positioned.fill(child: LightRays(color: Color(0x80FFFFFF))),
            const Positioned.fill(child: CustomPaint(painter: _ConfettiPainter())),
            Padding(padding: const EdgeInsets.fromLTRB(40, 24, 40, 6), child: FittedBox(fit: BoxFit.scaleDown, child: RewardContents(reward, size: 56, divided: true))),
          ]),
        ),
      ),
      Positioned(
        top: -15,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          laurel(false),
          Container(
            height: 33, constraints: const BoxConstraints(minWidth: 112), padding: const EdgeInsets.symmetric(horizontal: 18), alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9), border: Border.all(color: const Color(0xFFFFC94D), width: 2.5), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8A2AD8), Color(0xFF5A0CA8)]),
              boxShadow: const [BoxShadow(color: Color(0x59140A3A), offset: Offset(0, 3), blurRadius: 4)],
            ),
            child: Text(ref.watch(stringsProvider)('day', {'n': day}), style: Type.onDark.copyWith(fontSize: 20, height: 1.1)),
          ),
          laurel(true),
        ]),
      ),
      Positioned(top: -33, child: Image.asset(img('ui/popup_crown'), width: 32, excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
      if (claimed) const Positioned(right: -4, top: -6, child: _Tick(size: 30)),
    ]);
  }
}

/// Paper streamers at both ends of the card.
class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter();
  static const _pieces = [(26.0, .3, -.5, Color(0xFFFF4F93)), (17.0, .58, .4, Color(0xFF1F94F5)), (31.0, .84, -.7, Color(0xFFFFA81A))];
  @override
  void paint(Canvas canvas, Size size) {
    for (final right in const [false, true]) {
      for (final (x, y, turn, color) in _pieces) {
        canvas
          ..save()
          ..translate(right ? size.width - x : x, size.height * y)
          ..rotate(right ? -turn : turn);
        canvas.drawPath(Path()..moveTo(-8, 0)..quadraticBezierTo(-4, -6, 0, 0)..quadraticBezierTo(4, 6, 8, 0), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5
          ..color = color);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}

class RewardPopup extends ConsumerWidget {
  const RewardPopup(this.r, {super.key});
  final DailyReward r;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    return DialogPanel(title: t('reward'), mascot: 'pip_cheer', children: [
      Center(child: Image.asset(img('rewards/gift'), width: 104, excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
      const SizedBox(height: 12),
      RewardContents(r, size: 64),
      const SizedBox(height: 16),
      PopupButton(t('collect'), icon: 'check', onTap: () => Navigator.of(context).pop()),
    ]);
  }
}
