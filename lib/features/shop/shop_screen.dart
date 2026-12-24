import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../core/audio/audio_service.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../progression/records_screens.dart';

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});
  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  String _tab = 'boosters';
  @override
  Widget build(BuildContext context) {
    final t = ref.watch(stringsProvider), save = ref.watch(saveProvider);
    return GameScaffold(
      background: 'assets/images/backgrounds/background_shop.webp', title: t('shop'), trailing: const CoinDisplay(tappable: false),
      child: Column(children: [
        const SizedBox(height: 26),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: Tabs(values: const ['boosters', 'coins'], selected: _tab, label: t.call, onSelect: (v) => setState(() => _tab = v))),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: _tab == 'boosters'
              ? [
                  for (final b in ref.watch(contentProvider).boosters.values)
                    Padding(padding: const EdgeInsets.only(bottom: 12), child: GamePanel(padding: const EdgeInsets.all(12), child: Row(children: [
                      Image.asset(b.image, width: 60, excludeFromSemantics: true), const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t('booster_${b.type.name}'), style: context.strongStyle.copyWith(fontSize: 18)),
                        Text(t('booster_${b.type.name}_body'), style: context.labelStyle),
                        Text(t('owned', {'n': save.boosters[b.type] ?? 0}), style: context.labelStyle.copyWith(color: context.colors.accent)),
                      ])),
                      const SizedBox(width: 10),
                      SizedBox(width: 104, child: GameButton('', height: 50, trailing: CoinAmount(b.price, style: Type.onDark.copyWith(fontSize: 18)), color: Palette.teal, onTap: save.coins < b.price ? null : () {
                        if (ref.read(saveProvider.notifier).buyBooster(b.type)) ref.read(audioProvider).play(Sfx.coin);
                      })),
                    ]))),
                ]
              : [
                  GamePanel(child: Row(children: [Image.asset(img('rewards/chest'), width: 72, excludeFromSemantics: true), const SizedBox(width: 12), Expanded(child: Text(t('earn_coins'), style: context.bodyStyle))])),
                  const SizedBox(height: 14),
                  for (final (icon, key, route) in const [('daily', 'daily_rewards', '/daily'), ('missions', 'missions', '/missions'), ('event', 'event', '/event'), ('achievements', 'achievements', '/achievements')])
                    Padding(padding: const EdgeInsets.only(bottom: 8), child: GameButton(t(key), icon: icon, color: Palette.violet, onTap: () => context.push(route))),
                ]),
        ),
      ]),
    );
  }
}
