import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../game_engine/models/bubble.dart';
import '../../game_engine/rules/mode_rules.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';

Widget lobbyPic(String name, {double? width, double? height, BoxFit? fit}) => Image.asset(img(name), width: width, height: height, fit: fit, excludeFromSemantics: true, filterQuality: FilterQuality.medium);

/// Entry page of a mode: its [stage] stands on the horizon of the background, above the best score and the buttons.
class ModeLobby extends ConsumerWidget {
  const ModeLobby({super.key, required this.mode, required this.background, required this.body, required this.ornament, required this.stage, this.play, this.actions, this.stageSize = wideStage, this.floor = 747, this.horizon = .471, this.backdrop, this.leaderboardRim = const Color(0xFFD0B4FF)});
  final GameMode mode;

  /// Text key of [body], picture on the score plaque.
  final String background, body, ornament;

  /// Route of the play button, unless [actions] take its place. They are told whether the screen is short.
  final String? play;
  final List<Widget> Function(bool low)? actions;

  /// Drawn at [stageSize], in pixels of the mockups in `tool/assets/reference` from row 110 down.
  final Widget stage;
  final Size stageSize;

  /// Between the background and the content.
  final Widget? backdrop;
  final Color leaderboardRim;

  /// Row of the stage that lies on [horizon], a fraction of the background's height.
  final double floor, horizon;
  static const wideStage = Size(867, 785);

  /// Where the horizon lies on the screen, for a background of 1080x1920 that covers it from the centre.
  double _horizon(Size screen) => screen.height / 2 + (horizon - .5) * math.max(screen.height, screen.width * 1920 / 1080);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), best = ref.watch(saveProvider.select((s) => s.best(mode.name)));
    final screen = MediaQuery.sizeOf(context), low = screen.height < 640;
    return GameScaffold(
      background: 'assets/images/backgrounds/background_$background.webp', light: .25, backdrop: backdrop,
      child: Builder(builder: (context) {
        // The safe area has already been taken off the top here, so read it from the view.
        final top = MediaQueryData.fromView(View.of(context)).padding.top, width = math.min(screen.width, Metrics.contentWidth);
        final machine = math.max(160.0, _horizon(screen) - top);
        final k = math.min(width / stageSize.width, (machine - (low ? 22 : 0)) / floor); // Short screens keep the sign clear of the coin counter.
        return Stack(children: [
          Positioned.fill(
            child: SingleChildScrollView(
              child: Column(children: [
                SizedBox(
                  height: machine + (stageSize.height - floor) * k, width: double.infinity,
                  child: Align(alignment: Alignment.bottomCenter, child: SizedBox(width: stageSize.width * k, height: stageSize.height * k, child: FittedBox(child: stage))),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, low ? 6 : 16),
                  child: Column(children: [
                    _BestPanel(body: t(body), best: '${t('best_score')}: ${grouped(best)}', low: low, ornament: ornament),
                    SizedBox(height: low ? 8 : 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(children: [
                        if (actions != null)
                          ...actions!(low)
                        else ...[
                          LobbyButton(t('play'), art: 'ui/icon_play', color: const Color(0xFFFF8A0A), rim: const Color(0xFFFFD02E), height: low ? 50 : 66, onTap: () => context.push(play!)),
                          SizedBox(height: low ? 5 : 10),
                        ],
                        LobbyButton(t('leaderboard'), art: 'ui/podium', color: const Color(0xFF7038EC), rim: leaderboardRim, height: low ? 42 : 58, onTap: () => context.push('/leaderboard?mode=${mode.name}')),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Metrics.margin, 6, Metrics.margin, 0),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              GameIconButton('back', label: t('back'), onTap: () => context.canPop() ? context.pop() : context.go('/home')),
              const CoinDisplay(),
            ]),
          ),
        ]);
      }),
    );
  }
}

/// What the mode is about, and the best score on a plaque between laurels.
class _BestPanel extends StatelessWidget {
  const _BestPanel({required this.body, required this.best, required this.low, required this.ornament});
  final String body, best, ornament;
  final bool low;
  @override
  Widget build(BuildContext context) {
    final dark = context.colors.backdrop != null, surface = context.colors.surface;
    Widget laurel(bool flip) => Transform.flip(flipX: flip, child: lobbyPic('ui/popup_laurel', height: 54));
    return Container(
      width: double.infinity, padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0xFF4A0F96), width: 1.5),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFA24DF0), Color(0xFF7420C8)]),
        boxShadow: const [BoxShadow(color: Color(0x80140A3A), offset: Offset(0, 8), blurRadius: 16)],
      ),
      child: Container(
        padding: EdgeInsets.fromLTRB(16, low ? 8 : 14, 16, low ? 8 : 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(21),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? [surface, surface] : const [Color(0xFFFFF8E8), Color(0xFFFFEEDA)]),
        ),
        child: Column(children: [
          Text(body, textAlign: TextAlign.center, style: context.strongStyle.copyWith(fontSize: low ? 14 : 16.5, height: 1.18)),
          SizedBox(height: low ? 2 : 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
              laurel(false),
              Stack(alignment: Alignment.topCenter, children: [
                Container(
                  height: 42, margin: const EdgeInsets.only(top: 19), padding: const EdgeInsets.symmetric(horizontal: 22), alignment: Alignment.center, constraints: const BoxConstraints(minWidth: 206),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFFFB52E), width: 2.5),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7A24CC), Color(0xFF4A0F96)]),
                    boxShadow: const [BoxShadow(color: Color(0xFFB8660A), offset: Offset(0, 2.5))],
                  ),
                  child: Text(best, style: Type.onDark.copyWith(fontSize: 20, height: 1.2, fontVariations: const [FontVariation('wght', 800)])),
                ),
                lobbyPic(ornament, height: 28),
              ]),
              laurel(true),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Wide glossy capsule with a spark of light in its corner.
class LobbyButton extends StatelessWidget {
  const LobbyButton(this.text, {super.key, this.art, this.stars = 0, required this.color, required this.rim, required this.height, required this.onTap});
  final String text;
  final String? art;

  /// Difficulty, shown in a groove at the left end.
  final int stars;
  final Color color, rim;
  final double height;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => CandyTile(
        color: color, rim: rim, radius: height / 2, height: height, label: text, onTap: onTap,
        child: Stack(fit: StackFit.expand, children: [
          Positioned(
            left: height * .24, top: height * .13,
            child: Transform.rotate(angle: -.45, child: Container(width: height * .27, height: height * .15, decoration: BoxDecoration(color: const Color(0xA6FFFFFF), borderRadius: BorderRadius.circular(height)))),
          ),
          if (stars > 0)
            Positioned(
              left: height * .42, top: 0, bottom: 0, width: height * 1.62,
              child: Center(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: height * .1, vertical: height * .07),
                  decoration: BoxDecoration(color: Palette.darker(color, .45).withValues(alpha: .4), borderRadius: BorderRadius.circular(height), border: Border.all(color: const Color(0x40FFFFFF), width: 1.5)),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = 0; i < stars; i++) Image.asset(img('ui/popup_star'), width: height * .45, color: stars == 1 ? Palette.white : null, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
                  ])),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: stars > 0 ? height * 2.05 : 34),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (art != null) ...[lobbyPic(art!, height: height * .56), const SizedBox(width: 12)],
                  Text(text, style: Type.display.copyWith(fontSize: height * .45, height: 1.15, shadows: [Shadow(color: Palette.darker(color, .6), offset: const Offset(0, 2.5))])),
                ]),
              ),
            ),
          ),
        ]),
      );
}

/// A bubble with a white edge and a coloured glow, centred on [at] in a [Stack].
class LobbyBubble extends StatelessWidget {
  const LobbyBubble(this.color, this.at, this.diameter, this.glow, {super.key});
  final BubbleColor color;
  final Offset at;
  final double diameter;
  final Color glow;
  @override
  Widget build(BuildContext context) => Positioned(
        left: at.dx - diameter / 2, top: at.dy - diameter / 2,
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, color: Palette.white, boxShadow: [BoxShadow(color: glow.withValues(alpha: .75), blurRadius: 34, spreadRadius: 3)]),
          child: Padding(padding: const EdgeInsets.all(3), child: BubbleWidget(Bubble.normal(color), size: diameter - 6)),
        ),
      );
}
