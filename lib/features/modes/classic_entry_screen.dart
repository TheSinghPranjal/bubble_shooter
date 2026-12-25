import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../application/shooter_notifier.dart';
import '../../game_engine/models/bubble.dart';
import '../../game_engine/rules/mode_rules.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../../shared/widgets/popup.dart';
import 'mode_lobby.dart';

/// Garden lobby with one button for each difficulty.
class ClassicEntryScreen extends ConsumerWidget {
  const ClassicEntryScreen({super.key});
  static const _tones = [(Color(0xFF1DB41A), Color(0xFFA8F58A)), (Color(0xFFFF7A0A), Color(0xFFFFD08A)), (Color(0xFFF22A78), Color(0xFFFFB0CC))];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    return ModeLobby(
      mode: GameMode.classic, background: 'campaign_home', body: 'classic_body', ornament: 'ui/popup_crown',
      stage: _Garden(t('classic')), stageSize: _Garden.size, floor: _Garden.size.height, horizon: .324, backdrop: const _Haze(), leaderboardRim: const Color(0xFFFFCB5C),
      actions: (low) => [
        for (final d in Difficulty.values) ...[
          LobbyButton(t('difficulty_${d.name}'), stars: d.index + 1, color: _tones[d.index].$1, rim: _tones[d.index].$2, height: low ? 39 : 54, onTap: () => context.push(PlayRequest.classic(d).location)),
          _Caption(t('classic_${d.name}'), low: low),
          SizedBox(height: low ? 3 : 9),
        ],
      ],
    );
  }
}

/// Bright air behind the buttons, thinning out above the flowers.
class _Haze extends StatelessWidget {
  const _Haze();
  @override
  Widget build(BuildContext context) {
    final tint = context.colors.backdrop == null ? const Color(0xFF45C8FF) : const Color(0xFF0E2A5C);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint.withValues(alpha: 0), tint.withValues(alpha: .88), tint.withValues(alpha: .8), tint.withValues(alpha: 0)], stops: const [.28, .46, .74, .92]),
      ),
    );
  }
}

/// Rules of a difficulty, on a pale capsule under its button.
class _Caption extends StatelessWidget {
  const _Caption(this.text, {required this.low});
  final String text;
  final bool low;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 34), padding: EdgeInsets.symmetric(horizontal: 14, vertical: low ? 0 : 2), width: double.infinity,
        decoration: BoxDecoration(
          color: context.colors.backdrop == null ? const Color(0xF2E2EEFF) : context.colors.surface, borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x59143A6A), offset: Offset(0, 2.5), blurRadius: 3)],
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: context.strongStyle.copyWith(fontSize: low ? 13 : 15, height: 1.3))),
      );
}

/// Laid out in pixels of `tool/assets/reference/classic_mockup.png` from row 110 down.
class _Garden extends StatelessWidget {
  const _Garden(this.title);
  final String title;
  static const size = Size(867, 478), _glow = Color(0xFFE0F6FF);

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
        size: size,
        child: Stack(clipBehavior: Clip.none, children: [
          const Positioned(left: 144, top: 66, width: 560, height: 560, child: LightRays(color: Color(0xA6E8FAFF))),
          for (final (x, y, d) in const [(202.0, 233.0, 70.0), (644.0, 232.0, 70.0), (181.0, 383.0, 60.0), (639.0, 430.0, 48.0)]) Positioned(left: x - d / 2, top: y - d / 2, child: lobbyPic('ui/soft_bubble', width: d, height: d)),
          const Positioned.fill(
            child: Bobbing(
              distance: 10,
              child: Stack(children: [
                LobbyBubble(BubbleColor.red, Offset(424, 280), 156, _glow),
                LobbyBubble(BubbleColor.blue, Offset(498, 382), 152, _glow),
                LobbyBubble(BubbleColor.yellow, Offset(354, 382), 156, _glow),
              ]),
            ),
          ),
          Positioned(left: 193, top: 0, width: 481, height: 185, child: WoodenSign(title, art: 'ui/classic_sign', height: 185)),
        ]),
      );
}
