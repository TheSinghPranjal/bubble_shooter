import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../application/shooter_notifier.dart';
import '../../core/config/app_config.dart';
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
    final event = content.eventFor(n.week), eventReady = [for (var i = 0; i < event.tiers.length; i++) n.canClaimTier(event, i)].any((x) => x);
    return GameScaffold(
      background: 'assets/images/backgrounds/background_campaign_home.webp',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Row(
              children: [
                GameIconButton('profile', label: t('profile'), onTap: () => context.push('/profile')),
                const SizedBox(width: 10),
                Pill(
                  child: Row(
                    children: [
                      Image.asset(img('ui/star_full'), width: 22, excludeFromSemantics: true),
                      const SizedBox(width: 5),
                      Text('${save.totalStars}', style: Type.onDark),
                    ],
                  ),
                ),
                const Spacer(),
                const CoinDisplay(),
                const SizedBox(width: 10),
                GameIconButton('settings', label: t('settings'), onTap: () => context.push('/settings')),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (_, c) {
                final dock = ((c.maxWidth - 40) / 6 - 6).clamp(38.0, 54.0);
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: c.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Column(
                          children: [
                            Bobbing(child: Image.asset(img('illustrations/pip_happy'), width: (c.maxHeight * .22).clamp(80, 190), excludeFromSemantics: true)),
                            FittedBox(child: Text(AppConfig.title, style: Type.display.copyWith(fontSize: 44))),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Column(
                          children: [
                            if (save.session != null) ...[
                              GameButton(t('continue_game'), icon: 'play', color: Palette.teal, onTap: () => context.push(const PlayRequest.resume().location)),
                              const SizedBox(height: 10),
                            ],
                            GameButton(
                              '${t('world_${content.worlds[level.worldId - 1].key}')} · ${level.levelNumber}',
                              icon: 'play',
                              height: 68,
                              onTap: () => showLevelPreview(context, ref, level),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: ModeCard(icon: 'map', label: t('world_map'), color: Palette.violet, onTap: () => context.push('/worlds')),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ModeCard(
                                    icon: 'calendar',
                                    label: t('daily_challenge'),
                                    color: Palette.pink,
                                    badge: n.challengeAvailable,
                                    onTap: () => showLevelPreview(context, ref, content.dailyLevel(n.today)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: ModeCard(icon: 'classic', label: t('classic'), color: Palette.teal, onTap: () => context.push('/classic')),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ModeCard(icon: 'arcade', label: t('arcade'), color: const Color(0xFFB83BC4), onTap: () => context.push('/arcade')),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ModeCard(icon: 'rush', label: t('rush'), color: const Color(0xFFE8503A), onTap: () => context.push('/rush')),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            GameIconButton('daily', size: dock, label: t('daily_rewards'), color: Palette.pink, badge: n.canClaimDaily, onTap: () => context.push('/daily')),
                            GameIconButton('missions', size: dock, label: t('missions'), badge: missionReady, onTap: () => context.push('/missions')),
                            GameIconButton('event', size: dock, label: t('event'), badge: eventReady, onTap: () => context.push('/event')),
                            GameIconButton('achievements', size: dock, label: t('achievements'), badge: achievementReady, onTap: () => context.push('/achievements')),
                            GameIconButton('leaderboard', size: dock, label: t('leaderboard'), onTap: () => context.push('/leaderboard')),
                            GameIconButton('shop', size: dock, label: t('shop'), color: Palette.teal, onTap: () => context.push('/shop')),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ModeCard extends StatelessWidget {
  const ModeCard({super.key, required this.icon, required this.label, required this.color, required this.onTap, this.badge = false});
  final String icon, label;
  final Color color;
  final VoidCallback onTap;
  final bool badge;
  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    label: label,
    builder: (_, down) => Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: 88,
          width: double.infinity,
          margin: EdgeInsets.only(top: down ? 3 : 0, bottom: down ? 0 : 3),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Metrics.radius),
            border: Border.all(color: Palette.ink, width: 2.5),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(color, Palette.white, .3)!, color]),
            boxShadow: [BoxShadow(color: Palette.darker(color, .5), offset: Offset(0, down ? 1 : 5))],
          ),
          child: ExcludeSemantics(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GameIcon(icon, size: 36),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, style: Type.onDark),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (badge) const Positioned(right: -3, top: -4, child: NoticeDot()),
      ],
    ),
  );
}
