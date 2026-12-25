import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../game_engine/models/bubble.dart';
import '../../game_engine/rules/mode_rules.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import 'mode_lobby.dart';

/// Sunburst lobby: a bubbly logo over a cannon that has just fired.
class RushEntryScreen extends ConsumerWidget {
  const RushEntryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ModeLobby(
        mode: GameMode.colorRush, background: 'rush_entry', body: 'rush_body', play: '/rush/play', ornament: 'ui/popup_crown', stage: _Cannon(ref.watch(stringsProvider)('rush')));
}

/// Laid out in pixels of `tool/assets/reference/color_rush_mockup.png` from row 110 down.
class _Cannon extends StatelessWidget {
  const _Cannon(this.title);
  final String title;
  static const _warm = Color(0xFFFFE08A), _pink = Color(0xFFFF9AF0);

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
        size: ModeLobby.wideStage,
        child: Stack(clipBehavior: Clip.none, children: [
          for (final (x, y, size) in const [(332.0, 414.0, 38.0), (281.0, 474.0, 22.0), (551.0, 480.0, 46.0)]) Positioned(left: x - size / 2, top: y - size / 2, child: lobbyPic('ui/sparkle', width: size, height: size)),
          Positioned(left: 366, top: 400, child: lobbyPic('ui/rush_trail', width: 140, height: 160)),
          const Positioned.fill(child: Bobbing(distance: 18, child: Stack(children: [LobbyBubble(BubbleColor.yellow, Offset(454, 397), 126, _warm)]))),
          const LobbyBubble(BubbleColor.red, Offset(256, 720), 116, _pink),
          const LobbyBubble(BubbleColor.green, Offset(546, 726), 114, _pink),
          Positioned(left: 270, top: 500, child: lobbyPic('ui/rush_cannon', width: 270, height: 285)),
          const LobbyBubble(BubbleColor.blue, Offset(630, 742), 112, _pink),
          const LobbyBubble(BubbleColor.red, Offset(228, 176), 116, _warm),
          const LobbyBubble(BubbleColor.green, Offset(640, 174), 112, _warm),
          const LobbyBubble(BubbleColor.yellow, Offset(322, 288), 114, _warm),
          const LobbyBubble(BubbleColor.blue, Offset(244, 246), 120, _warm),
          const LobbyBubble(BubbleColor.purple, Offset(618, 242), 122, _warm),
          const LobbyBubble(BubbleColor.purple, Offset(382, 112), 84, _warm),
          const LobbyBubble(BubbleColor.purple, Offset(492, 112), 84, _warm),
          Positioned(left: 378, top: -16, child: lobbyPic('ui/rush_bolt', width: 126, height: 142)),
          Positioned(left: 262, top: 74, width: 350, height: 244, child: FittedBox(child: _Logo(title))),
        ]),
      );
}

/// The first word golden, the rest white below it, on one thick violet outline.
class _Logo extends StatelessWidget {
  const _Logo(this.title);
  final String title;
  static const _gold = [Color(0xFFFFF27A), Color(0xFFFFCB1F), Color(0xFFFF9A0A)], _white = [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFFD9CCFF)];

  @override
  Widget build(BuildContext context) {
    final cut = title.indexOf(' '), lines = cut < 0 ? [title] : [title.substring(0, cut), title.substring(cut + 1)];
    Widget stacked(Widget Function(int i, TextStyle style) line) => Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < lines.length; i++) line(i, Type.display.copyWith(fontSize: i == 0 ? 100 : 118, height: .8, letterSpacing: 1, shadows: const [])),
        ]);
    Widget outline(Color color, double width, double drop) => Transform.translate(
          offset: Offset(0, drop),
          child: stacked((i, style) => Text(lines[i], style: style.merge(TextStyle(foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeJoin = StrokeJoin.round
            ..color = color)))),
        );
    return Semantics(
      label: title,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Stack(children: [
            outline(const Color(0xFF3A0F8A), 40, 8),
            outline(const Color(0xFF6A2CC8), 34, 0),
            outline(const Color(0xFF3A0F8A), 14, 5),
            stacked((i, style) => ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: i == 0 ? _gold : _white, stops: const [.2, .5, .85]).createShader(r),
                  child: Text(lines[i], style: style),
                )),
          ]),
        ),
      ),
    );
  }
}
