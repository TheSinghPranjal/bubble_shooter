import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../core/audio/audio_service.dart';
import '../../core/config/app_config.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';

/// Shown while content, art and the save load. Text here is fixed because strings are part of what loads.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _left = false;

  void _enter() {
    if (_left || !mounted) return;
    _left = true;
    final save = ref.read(saveProvider);
    ref.read(audioProvider)
      ..apply(save.settings)
      ..playMusic(Music.menu);
    context.go(save.onboarded ? '/home' : '/welcome');
  }

  @override
  Widget build(BuildContext context) {
    final boot = ref.watch(bootProvider);
    if (boot.hasValue) WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
    return Stack(fit: StackFit.expand, children: [
      const GameBackground('assets/images/backgrounds/background_campaign_home.webp'),
      Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.asset(img('illustrations/pip_happy'), width: 170, excludeFromSemantics: true),
            const SizedBox(height: 12),
            Text(AppConfig.title, textAlign: TextAlign.center, style: Type.display.copyWith(fontSize: 44)),
            const SizedBox(height: 24),
            if (boot.hasError) ...[
              Text('The game could not load.', style: Type.onDark),
              const SizedBox(height: 12),
              GameButton('Try again', expand: false, onTap: () => ref.invalidate(bootProvider)),
            ] else
              TweenAnimationBuilder(tween: Tween(begin: 0.0, end: boot.hasValue ? 1.0 : .8), duration: const Duration(milliseconds: 900), builder: (_, v, _) => SizedBox(width: 200, child: GameProgressBar(v, color: Palette.gold))),
          ]),
        ),
      ),
    ]);
  }
}
