import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../application/shooter_notifier.dart';
import '../../core/config/app_config.dart';
import '../../data/models/content.dart';
import '../../game_engine/models/bubble.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../campaign/level_preview.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), save = ref.watch(saveProvider), n = ref.read(saveProvider.notifier), content = ref.watch(contentProvider);
    final level = n.currentLevel;
    final missionReady = content.missionsFor(n.today).any(n.canClaimMission), achievementReady = content.achievements.any(n.canClaimAchievement);
    return GameScaffold(
      background: 'assets/images/backgrounds/background_campaign_home.webp',
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Row(children: [
            const _CoinCounter(),
            const SizedBox(width: 12),
            _Counter(icon: 'ui/star_full', text: '${save.totalStars}'),
            const Spacer(),
            GameIconButton('settings', round: true, color: const Color(0xFF1F6BFF), label: t('settings'), onTap: () => context.push('/settings')),
          ]),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, c) {
              final compact = c.maxHeight < 540, tile = compact ? 64.0 : 78.0;
              return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Image.asset('assets/images/ui/logo.webp', height: math.min(c.maxHeight * (!compact ? .25 : save.session == null ? .22 : .165), (c.maxWidth - 32) * .52), semanticLabel: AppConfig.title, filterQuality: FilterQuality.medium),
                  ),
                  _Scene(height: (c.maxHeight * (compact ? (save.session == null ? .2 : .165) : save.session == null ? .28 : .22)).clamp(70, 300)),
                  Column(children: [
                    if (save.session != null) ...[
                      _ContinueButton(place: _savedPlace(t, content, save.session!), height: compact ? 46 : 54, onTap: () => context.push(const PlayRequest.resume().location)),
                      SizedBox(height: compact ? 4 : 8),
                    ],
                    _CampaignButton(place: '${t('world_${content.worlds[level.worldId - 1].key}')} · ${level.levelNumber}', height: tile, onTap: () => showLevelPreview(context, ref, level)),
                    const SizedBox(height: 8),
                    Row(children: [
                      for (final (i, (key, color, rim)) in const [('classic', Color(0xFF1488F5), Color(0xFF9ADCFF)), ('arcade', Color(0xFFFF7A14), Color(0xFFFFD9A0)), ('rush', Color(0xFF9A35EA), Color(0xFFE0B8FF))].indexed) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(child: _ModeTile(art: 'ui/mode_$key', label: t(key), color: color, rim: rim, height: tile, onTap: () => context.push('/$key'))),
                      ],
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      for (final (i, (art, label, badge, onTap)) in [
                        ('ui/dock_challenge', t('daily_challenge'), n.challengeAvailable, () => showLevelPreview(context, ref, content.dailyLevel(n.today))),
                        ('ui/dock_rewards', t('rewards'), n.canClaimDaily || missionReady, () => context.push('/daily')),
                        ('ui/dock_achievements', t('achievements'), achievementReady, () => context.push('/achievements')),
                        ('ui/popup_map', t('map'), false, () => context.push('/worlds')),
                      ].indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(child: _DockTile(art: art, label: label, badge: badge, onTap: onTap)),
                      ],
                    ]),
                    const SizedBox(height: 10),
                  ]),
                ]),
              ),
            );
            },
          ),
        ),
      ]),
    );
  }
}

/// Where the stored game was left, such as "Candy Valley · 7" or "Arcade · Stage 3".
String _savedPlace(Translate t, GameContent content, Map<String, dynamic> session) {
  final level = content.level(session['levelId'] as String? ?? '');
  if (level != null) return level.worldId == 0 ? t('daily_challenge') : '${t('world_${content.worlds[level.worldId - 1].key}')} · ${level.levelNumber}';
  return switch (session['rules']) {
    {'mode': 'arcade'} => '${t('arcade')} · ${t('stage')} ${session['stage']}',
    {'mode': 'classic', 'difficulty': final String d} => '${t('classic')} · ${t('difficulty_$d')}',
    _ => '',
  };
}

/// Dark capsule with its icon overlapping the left end.
class _Counter extends StatelessWidget {
  const _Counter({required this.icon, required this.text, this.plus = false});
  final String icon, text;
  final bool plus;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 40,
        child: Stack(alignment: Alignment.centerLeft, children: [
          Container(
            height: 32, margin: const EdgeInsets.only(left: 12), padding: EdgeInsets.fromLTRB(30, 0, plus ? 5 : 16, 0),
            decoration: BoxDecoration(color: const Color(0xE6123A6E), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x8078B8F0), width: 1.5)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              MidText(text, style: Type.onDark.copyWith(fontSize: 18)),
              if (plus) ...[
                const SizedBox(width: 8),
                Container(
                  width: 24, height: 24, alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle, border: Border.all(color: const Color(0xFFB8F7A0), width: 1.5),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4FD83A), Color(0xFF17901E)]),
                  ),
                  child: const GameIcon('cart_add', size: 16),
                ),
              ],
            ]),
          ),
          Image.asset(img(icon), width: 38, excludeFromSemantics: true),
        ]),
      );
}

/// Current balance; opens the shop.
class _CoinCounter extends ConsumerWidget {
  const _CoinCounter();
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      Pressable(onTap: () => context.push('/shop'), label: ref.watch(stringsProvider)('shop'), builder: (_, _) => _Counter(icon: 'ui/coin', text: grouped(ref.watch(coinsProvider)), plus: true));
}

/// Pip, the cannon and the signpost on the lawn. The sign opens the world map.
class _Scene extends ConsumerWidget {
  const _Scene({required this.height});
  final double height;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), worlds = ref.watch(contentProvider).worlds;
    final lines = [
      t('worlds_count', {'n': worlds.length}),
      t('levels_count', {'n': grouped(worlds.length * AppConfig.levelsPerWorld)}),
      t('modes_count', {'n': 4}),
    ];
    return SizedBox(
      height: height, width: double.infinity,
      child: FittedBox(
        child: SizedBox(
          width: 361, height: 215,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(left: 0, bottom: 0, child: Bobbing(distance: 5, child: Image.asset(img('illustrations/pip_happy'), width: 122, excludeFromSemantics: true))),
            // Cannon art shares one scale: 200 units of vase to 260 of base.
            Positioned(left: 129, bottom: 14, width: 84, child: Image.asset(img('ui/cannon_barrel'), excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
            Positioned(left: 122, bottom: 2, width: 98, child: Image.asset(img('ui/cannon_base'), excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
            const Positioned(left: 148, bottom: 35.5, child: BubbleWidget(Bubble.normal(BubbleColor.pink), size: 46)),
            for (final (i, (x, y, r)) in const [(173.0, 142.0, 7.0), (177.0, 160.0, 6.0), (182.0, 177.0, 5.5), (188.0, 193.0, 5.0), (195.0, 208.0, 4.5)].indexed)
              Positioned(
                key: ValueKey(i), left: x - r, bottom: y, width: r * 2, height: r * 2,
                child: DecoratedBox(decoration: BoxDecoration(color: Palette.bubble(BubbleColor.pink), shape: BoxShape.circle, border: Border.all(color: Palette.white, width: 1.5))),
              ),
            Positioned(
              right: -4, bottom: 0, width: 150, height: 150 * 520 / 430,
              child: Pressable(
                onTap: () => context.push('/worlds'), label: t('world_map'),
                builder: (_, down) => AnimatedScale(
                  scale: down ? .96 : 1, duration: const Duration(milliseconds: 80),
                  child: ExcludeSemantics(
                    child: FittedBox(
                      child: SizedBox(
                        width: 430, height: 520,
                        child: Stack(children: [
                          Image.asset(img('ui/home_sign'), width: 430, height: 520, filterQuality: FilterQuality.medium),
                          for (final (i, line) in lines.indexed)
                            Positioned(
                              left: 156, top: 97.0 + 120 * i, width: 202, height: 68,
                              child: Transform.rotate(angle: -4 * math.pi / 180, child: FittedBox(fit: BoxFit.scaleDown, child: Text(line, style: Type.display.copyWith(fontSize: 42)))),
                            ),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Returns to the stored game and names it.
class _ContinueButton extends ConsumerWidget {
  const _ContinueButton({required this.place, required this.height, required this.onTap});
  final String place;
  final double height;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = ref.watch(stringsProvider)('continue_game');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: CandyTile(
        color: const Color(0xFFF57C10), rim: const Color(0xFFFFE3B0), radius: height / 2, height: height, label: place.isEmpty ? title : '$title, $place', onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const GameIcon('play', size: 28),
              const SizedBox(width: 6),
              Text(title, style: Type.display.copyWith(fontSize: 22, height: 1.15, shadows: const [Shadow(color: Color(0xFF7A3200), offset: Offset(0, 2))])),
              if (place.isNotEmpty) ...[
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0x73702C00), borderRadius: BorderRadius.circular(13)),
                  child: Text(place, style: Type.onDark),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _CampaignButton extends ConsumerWidget {
  const _CampaignButton({required this.place, required this.height, required this.onTap});
  final String place;
  final double height;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(42), boxShadow: const [BoxShadow(color: Color(0x99FFE94D), blurRadius: 16)]),
        child: CandyTile(
          color: const Color(0xFF1FA62B), rim: const Color(0xFFFFE27A), radius: height / 2, height: height, label: '${t('campaign')}, $place', onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const GameIcon('play', size: 48),
                const SizedBox(width: 6),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(t('campaign'), style: Type.display.copyWith(fontSize: 31, shadows: const [Shadow(color: Color(0xFF0B5A14), offset: Offset(0, 2.5))])),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0x73053D0C), borderRadius: BorderRadius.circular(14)),
                    child: Text(place, style: Type.onDark),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({required this.art, required this.label, required this.color, required this.rim, required this.height, required this.onTap});
  final String art, label;
  final Color color, rim;
  final double height;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => CandyTile(
        color: color, rim: rim, height: height, label: label, onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Image.asset(img(art), height: height * .46 - (height < 78 ? 5 : 0), excludeFromSemantics: true, filterQuality: FilterQuality.medium),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: Type.display.copyWith(fontSize: 20, height: 1.15, shadows: [Shadow(color: Palette.darker(color, .55), offset: const Offset(0, 2))]))),
          ]),
        ),
      );
}

class _DockTile extends StatelessWidget {
  const _DockTile({required this.art, required this.label, required this.onTap, this.badge = false});
  final String art, label;
  final VoidCallback onTap;
  final bool badge;
  @override
  Widget build(BuildContext context) => CandyTile(
        color: const Color(0xFFF7E3BE), rim: const Color(0xFFFFF6E0), radius: 18, height: 74, label: label, badge: badge, onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Image.asset(img(art), height: 34, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
            // Two short words read better stacked than shrunk onto one line.
            SizedBox(height: 27, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label.replaceFirst(' ', '\n'), textAlign: TextAlign.center, style: Type.strong.copyWith(fontSize: 13, height: 1))))),
          ]),
        ),
      );
}
