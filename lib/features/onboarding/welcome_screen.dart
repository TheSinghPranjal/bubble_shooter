import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../application/shooter_notifier.dart';
import '../../core/config/app_config.dart';
import '../../game_engine/models/bubble.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../settings/settings_screen.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});
  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  int _page = 0;

  void _finish({required bool play}) {
    ref.read(saveProvider.notifier).finishOnboarding();
    context.go('/home');
    if (play) context.push(const PlayRequest.level('world_01_level_001').location);
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(stringsProvider);
    Bubble b(BubbleColor c) => Bubble.normal(c);
    final art = [
      Image.asset(img('illustrations/pip_happy'), height: 190, excludeFromSemantics: true),
      Row(mainAxisSize: MainAxisSize.min, children: [for (final c in [BubbleColor.red, BubbleColor.red, BubbleColor.red]) Padding(padding: const EdgeInsets.all(3), child: BubbleWidget(b(c), size: 66))]),
      Row(mainAxisSize: MainAxisSize.min, children: [for (final a in ['bomb', 'rainbow', 'fireball', 'extra_shots']) Padding(padding: const EdgeInsets.all(5), child: Image.asset(img('boosters/booster_$a'), width: 62, excludeFromSemantics: true))]),
    ][_page];
    return GameScaffold(
      background: 'assets/images/backgrounds/background_campaign_home.webp',
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          if (_page == 0) const Align(alignment: Alignment.centerRight, child: SizedBox(width: 220, child: LanguagePicker())),
          Expanded(child: Center(child: Bobbing(child: art))),
          Text(_page == 0 ? AppConfig.title : t('welcome_title_$_page'), textAlign: TextAlign.center, style: Type.display),
          const SizedBox(height: 14),
          GamePanel(child: Text(t('welcome_body_$_page'), textAlign: TextAlign.center, style: context.bodyStyle.copyWith(fontSize: 18))),
          const SizedBox(height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 3; i++) Container(margin: const EdgeInsets.all(4), width: i == _page ? 26 : 10, height: 10, decoration: BoxDecoration(color: i == _page ? Palette.gold : const Color(0x80FFFFFF), borderRadius: BorderRadius.circular(5))),
          ]),
          const SizedBox(height: 14),
          GameButton(t(_page < 2 ? 'next' : 'lets_play'), onTap: () => _page < 2 ? setState(() => _page++) : _finish(play: true)),
          const SizedBox(height: 8),
          Pressable(onTap: () => _finish(play: false), builder: (_, _) => Padding(padding: const EdgeInsets.all(12), child: Text(t('skip'), style: Type.onDark))),
        ]),
      ),
    );
  }
}
