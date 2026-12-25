import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../application/shooter_notifier.dart';
import '../../game_engine/models/bubble.dart';
import '../../game_engine/rules/mode_rules.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import 'mode_lobby.dart';

/// Neon lobby: a glowing sign, bubbles and a joystick standing on the horizon of the background.
class ArcadeEntryScreen extends ConsumerWidget {
  const ArcadeEntryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ModeLobby(
        mode: GameMode.arcade, background: 'arcade_entry', body: 'arcade_body', play: const PlayRequest.arcade().location, ornament: 'ui/trophy', stage: _Machine(ref.watch(stringsProvider)('arcade')));
}

/// Sign, bubbles and joystick, laid out in pixels of `tool/assets/reference/arcade_mockup.png` from row 110 down.
class _Machine extends StatelessWidget {
  const _Machine(this.title);
  final String title;
  static const _bubbles = [
    (BubbleColor.green, Offset(201, 481), 108.0, Color(0xFF3DFF8A)), (BubbleColor.yellow, Offset(309, 422), 110.0, Color(0xFFFFA63D)), (BubbleColor.red, Offset(434, 378), 120.0, Color(0xFFFF4FD0)),
    (BubbleColor.blue, Offset(558, 422), 110.0, Color(0xFF3D9BFF)), (BubbleColor.purple, Offset(665, 481), 108.0, Color(0xFFB04FFF)),
  ];

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
        size: ModeLobby.wideStage,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 134, top: 465, child: lobbyPic('ui/arcade_stick', width: 600, height: 320)),
          Positioned.fill(
            child: Bobbing(
              distance: 14,
              child: Stack(children: [
                for (final (color, at, d, glow) in _bubbles)
                  LobbyBubble(color, at, d, glow),
              ]),
            ),
          ),
          for (final left in const [true, false]) Positioned(left: left ? 87 : 660, top: 168, child: Transform.flip(flipX: !left, child: lobbyPic('ui/neon_star', width: 120, height: 120))),
          Positioned(
            left: 180, top: -9, width: 507, height: 313,
            child: Stack(fit: StackFit.expand, children: [
              lobbyPic('ui/arcade_sign'),
              Padding(padding: const EdgeInsets.fromLTRB(56, 148, 56, 44), child: FittedBox(child: _GoldTitle(title))),
            ]),
          ),
        ]),
      );
}

/// Golden letters with a red lip and a dark edge.
class _GoldTitle extends StatelessWidget {
  const _GoldTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final style = Type.display.copyWith(fontSize: 90, height: 1.15);
    return Stack(children: [
      ExcludeSemantics(
        child: Text(text, style: style.copyWith(color: const Color(0xFFE8380A), shadows: const [
          Shadow(color: Color(0xFFE8380A), offset: Offset(0, 5)), Shadow(color: Color(0xFF3A0560), offset: Offset(0, 10)), Shadow(color: Color(0xFF3A0560), offset: Offset(-4, 4)), Shadow(color: Color(0xFF3A0560), offset: Offset(4, 4)), Shadow(color: Color(0xFF3A0560), offset: Offset(0, -3)),
        ])),
      ),
      ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF27A), Color(0xFFFFCB1F), Color(0xFFFF9A0A)], stops: [.2, .5, .8]).createShader(r),
        child: Text(text, style: style.copyWith(shadows: const [])),
      ),
    ]);
  }
}
