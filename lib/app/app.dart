import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/providers.dart';
import '../core/config/app_config.dart';
import '../data/models/game_save.dart';
import '../shared/theme/theme.dart';
import 'app_router.dart';

class BubblePopApp extends ConsumerStatefulWidget {
  const BubblePopApp({super.key});
  @override
  ConsumerState<BubblePopApp> createState() => _BubblePopAppState();
}

class _BubblePopAppState extends ConsumerState<BubblePopApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.read(audioProvider).setBackground(false);
    if (state == AppLifecycleState.paused) ref.read(audioProvider).setBackground(true);
  }

  GameColors _colors(BuildContext context, AppThemeMode theme) => switch (theme) {
        AppThemeMode.light => GameColors.light,
        AppThemeMode.dark => GameColors.dark,
        AppThemeMode.system => MediaQuery.platformBrightnessOf(context) == Brightness.dark ? GameColors.dark : GameColors.light,
      };

  @override
  Widget build(BuildContext context) {
    if (ref.watch(bootProvider).hasValue) {
      ref.listen<GameSettings>(settingsProvider, (_, s) => ref.read(audioProvider).apply(s));
    }
    final theme = ref.watch(bootProvider).hasValue ? ref.watch(settingsProvider.select((s) => s.theme)) : AppThemeMode.system;
    return WidgetsApp.router(
      title: AppConfig.title, color: Palette.violet, debugShowCheckedModeBanner: false, textStyle: Type.body, routerConfig: ref.watch(routerProvider),
      // Text may grow for accessibility, up to what the fixed game layouts can hold.
      builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: GameTheme(colors: _colors(context, theme), child: child!)),
    );
  }
}
