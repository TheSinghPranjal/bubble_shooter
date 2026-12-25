import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../application/providers.dart';
import '../application/shooter_notifier.dart';
import '../features/campaign/level_select_screen.dart';
import '../features/campaign/world_map_screen.dart';
import '../features/color_rush/color_rush_screen.dart';
import '../features/gameplay/gameplay_screen.dart';
import '../features/home/home_screen.dart';
import '../features/modes/arcade_entry_screen.dart';
import '../features/modes/classic_entry_screen.dart';
import '../features/modes/rush_entry_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/progression/daily_screen.dart';
import '../features/progression/goals_screens.dart';
import '../features/progression/records_screens.dart';
import '../features/settings/settings_screen.dart';
import '../features/shop/shop_screen.dart';
import '../features/splash/splash_screen.dart';
import '../game_engine/rules/mode_rules.dart';
import '../shared/theme/theme.dart';

/// Every route in the app.
final routerProvider = Provider<GoRouter>((ref) {
  GoRoute page(String path, Widget Function(GoRouterState s) build) => GoRoute(
        path: path,
        pageBuilder: (_, s) => CustomTransitionPage(
          key: s.pageKey, transitionDuration: Metrics.page, reverseTransitionDuration: Metrics.page, child: build(s),
          transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
        ),
      );
  final router = GoRouter(
    // Nothing but the splash can be shown before content and the save are loaded.
    redirect: (_, s) => !ref.read(bootProvider).hasValue && s.matchedLocation != '/' ? '/' : null,
    routes: [
      page('/', (_) => const SplashScreen()),
      page('/welcome', (_) => const WelcomeScreen()),
      page('/home', (_) => const HomeScreen()),
      page('/worlds', (_) => const WorldMapScreen()),
      page('/worlds/:id', (s) => LevelSelectScreen((int.tryParse(s.pathParameters['id']!) ?? 1).clamp(1, ref.read(contentProvider).worlds.length))),
      page('/play', (s) => GameplayScreen(PlayRequest.fromQuery(s.uri.queryParameters), key: ValueKey(s.uri.toString()))),
      page('/classic', (_) => const ClassicEntryScreen()),
      page('/arcade', (_) => const ArcadeEntryScreen()),
      page('/rush', (_) => const RushEntryScreen()),
      page('/rush/play', (_) => const ColorRushScreen()),
      page('/shop', (_) => const ShopScreen()),
      page('/daily', (_) => const DailyScreen()),
      page('/missions', (_) => const MissionsScreen()),
      page('/achievements', (_) => const AchievementsScreen()),
      page('/leaderboard', (s) => LeaderboardScreen(initial: GameMode.values.asNameMap()[s.uri.queryParameters['mode']] ?? GameMode.classic)),
      page('/settings', (_) => const SettingsScreen()),
    ],
    errorBuilder: (_, _) => const SplashScreen(),
  );
  ref.onDispose(router.dispose);
  return router;
});
