import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../core/audio/audio_service.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../../shared/widgets/popup.dart';

String _goal(Translate t, String metric, int target) => t('goal_$metric', {'n': grouped(target)});

/// One claimable goal; missions and achievements share it.
class GoalTile extends ConsumerWidget {
  const GoalTile({super.key, required this.title, required this.current, required this.target, required this.coins, required this.claimed, required this.onClaim, this.image = 'rewards/medal'});
  final String title, image;
  final int current, target, coins;
  final bool claimed;

  /// Null until the goal is reached.
  final VoidCallback? onClaim;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), shown = current.clamp(0, target), dark = context.colors.backdrop != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: _GoldPanel(
        color: claimed ? context.colors.done : null,
        child: Row(children: [
            Image.asset(img(image), width: 48, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
            const SizedBox(width: 10),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              _GoalTitle(title),
              const SizedBox(height: 5),
              // Any progress at all shows as a rounded drop.
              GameProgressBar(target == 0 || shown == 0 ? 0 : math.max(.06, shown / target), color: const Color(0xFF2FBF1B), height: 17),
              const SizedBox(height: 2),
              Text('${grouped(shown)} / ${grouped(target)}', style: context.labelStyle),
            ])),
            Container(width: 1.5, height: 48, margin: const EdgeInsets.fromLTRB(10, 0, 9, 0), color: dark ? const Color(0x33FFFFFF) : const Color(0xFFEBD3B4)),
            SizedBox(
              width: 88,
              child: claimed
                  ? const Center(child: GameIcon('check', color: Palette.teal, size: 36))
                  : onClaim == null
                      ? Center(child: _Prize(coins))
                      : CandyTile(
                          color: PopupTone.primary.color, rim: PopupTone.primary.rim, radius: 24, height: 56, label: '${t('claim')}, ${grouped(coins)}',
                          onTap: () {
                            onClaim!();
                            ref.read(audioProvider).play(Sfx.coin);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(t('claim'), style: Type.onDark.copyWith(fontSize: 18, height: 1.15, shadows: const [Shadow(color: Color(0xFF14500A), offset: Offset(0, 1.5))])),
                              CoinAmount(coins, style: Type.onDark.copyWith(fontSize: 14, height: 1.1)),
                            ])),
                          ),
                        ),
            ),
          ]),
      ),
    );
  }
}

/// Shrinks a little to stay on one line, and wraps only when that is not enough.
class _GoalTitle extends StatelessWidget {
  const _GoalTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final style = context.strongStyle.copyWith(height: 1.2), scaler = MediaQuery.textScalerOf(context);
        final p = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)..layout();
        // A hair under the exact fit, so rounding cannot wrap it.
        final fit = c.maxWidth / p.width * .99;
        p.dispose();
        return Text(text, style: fit >= 1 || fit < .8 ? style : style.copyWith(fontSize: style.fontSize! * fit));
      });
}

/// Cream card with a golden edge that is thicker below.
class _GoldPanel extends StatelessWidget {
  const _GoldPanel({required this.child, this.color});
  final Widget child;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final dark = context.colors.backdrop != null, fill = color ?? (dark ? context.colors.surface : null);
    return Container(
      padding: const EdgeInsets.fromLTRB(2.5, 2.5, 2.5, 4.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Metrics.radius),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFDC7A), Color(0xFFF0A02C)]),
        boxShadow: const [BoxShadow(color: Color(0x59082A6A), offset: Offset(0, 5), blurRadius: 9)],
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(11, 9, 9, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Metrics.radius - 2.5), color: fill,
          gradient: fill != null ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFAEF), Color(0xFFFFEDD8)]),
        ),
        child: child,
      ),
    );
  }
}

/// Coins a goal will pay, on a golden capsule.
class _Prize extends StatelessWidget {
  const _Prize(this.coins);
  final int coins;
  @override
  Widget build(BuildContext context) => Container(
        height: 36, width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFFFF0B0), width: 1.5),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFFFC53A)]),
          boxShadow: const [BoxShadow(color: Color(0xFFD98A1E), offset: Offset(0, 2))],
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: CoinAmount(coins, style: Type.strong.copyWith(fontSize: 18, height: 1.1, color: Palette.ink))),
      );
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
          GoalTile(title: _goal(t, m.metric, m.target), current: p.counters[m.metric] ?? 0, target: m.target, coins: m.coins, claimed: p.claimed.contains(m.id), image: 'rewards/gift', onClaim: n.canClaimMission(m) ? () => n.claimMission(m) : null),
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
      background: 'assets/images/backgrounds/background_achievements.webp', title: t('achievements'), banner: _TrophyBanner(t('achievements')),
      child: ListView.builder(
        padding: const EdgeInsets.all(16), itemCount: goals.length,
        itemBuilder: (_, i) {
          final g = goals[i];
          return GoalTile(title: _goal(t, g.metric, g.target), current: n.metric(g.metric), target: g.target, coins: g.coins, claimed: save.achievements.contains(g.id), onClaim: n.canClaimAchievement(g) ? () => n.claimAchievement(g) : null);
        },
      ),
    );
  }
}

/// Trophy between laurels, standing on the title ribbon.
class _TrophyBanner extends StatelessWidget {
  const _TrophyBanner(this.title);
  final String title;
  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context), narrow = screen.width < 360, k = narrow || screen.height < 640 ? .72 : 1.0;
    final width = narrow ? 214.0 : 268 * k, ribbon = width * 190 / 700, cup = 74 * k;
    Widget laurel(bool flip) => Transform.flip(flipX: flip, child: Image.asset(img('ui/popup_laurel'), height: 46 * k, excludeFromSemantics: true, filterQuality: FilterQuality.medium));
    Widget star = Image.asset(img('ui/star_full'), width: 21 * k, excludeFromSemantics: true, filterQuality: FilterQuality.medium);
    // On narrow screens the coin counter needs the stars' place.
    Widget side(bool flip) => Column(mainAxisSize: MainAxisSize.min, children: [if (!narrow) star, laurel(flip)]);
    return SizedBox(
      width: width, height: cup + ribbon * .9,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Positioned(left: 20, right: 20, top: -cup * .55, height: cup * 2.1, child: const LightRays(color: Color(0x8CFFF3C0))),
        Positioned(
          top: 0, height: cup + 6,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            side(false),
            Image.asset(img('ui/trophy'), height: cup + 6, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
            side(true),
          ]),
        ),
        Positioned(
          left: 0, top: cup - ribbon * .1, width: width, height: ribbon,
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(img('ui/popup_ribbon'), excludeFromSemantics: true, filterQuality: FilterQuality.medium),
            Padding(
              padding: EdgeInsets.fromLTRB(width * .19, ribbon * .14, width * .19, ribbon * .34),
              child: FittedBox(child: Text(title, style: Type.display.copyWith(fontSize: 31, height: 1.15, shadows: const [Shadow(color: Color(0xFF2E0458), offset: Offset(0, 2.5))]))),
            ),
          ]),
        ),
      ]),
    );
  }
}

