import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../theme/theme.dart';
import 'components.dart';

/// The body of every popup: ribbon title, gold-edged panel with corner flowers, and a mascot peeking over the ribbon.
class DialogPanel extends StatelessWidget {
  const DialogPanel({super.key, required this.title, required this.children, this.onClose, this.mascot, this.emblem});
  final String title;
  final List<Widget> children;
  final VoidCallback? onClose;

  /// Illustration name, such as `pip_cheer`.
  final String? mascot;

  /// Picture hanging below the ribbon, such as `ui/popup_calendar`; the ribbon then wears a crown.
  final String? emblem;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        const overhang = 12.0, pip = 124.0;
        final low = MediaQuery.sizeOf(context).height < 640, crown = low ? 38.0 : 50.0, emblemSize = low ? 48.0 : 68.0;
        final ribbonWidth = c.maxWidth + overhang * 2, ribbon = ribbonWidth * 190 / 700;
        final ribbonTop = mascot != null ? pip * .74 : emblem != null ? crown * .84 : 0.0, panelTop = ribbonTop + ribbon * .42;
        final dark = context.colors.backdrop != null, surface = context.colors.surface;
        Widget pic(String name, {double? width, double? height}) => Image.asset(img(name), width: width, height: height, excludeFromSemantics: true, filterQuality: FilterQuality.medium);
        return Stack(clipBehavior: Clip.none, children: [
          if (emblem != null) Positioned(left: 20, right: 20, top: ribbonTop - crown * 1.7, height: crown * 3, child: const LightRays(color: Color(0x99FFE08A))),
          if (mascot != null) Positioned(left: 0, right: 0, top: ribbonTop - pip * .9, height: pip * 1.9, child: const LightRays(color: Color(0x80FFE08A))),
          Container(
            margin: EdgeInsets.only(top: panelTop), padding: const EdgeInsets.all(3.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(34),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9A35EA), Color(0xFFD9A0FF), Color(0xFFFFC94D), Color(0xFFE8922A)], stops: [0, .3, .6, 1]),
              boxShadow: const [BoxShadow(color: Color(0x80140A3A), offset: Offset(0, 12), blurRadius: 24)],
            ),
            child: Container(
              padding: EdgeInsets.fromLTRB(18, ribbon * (emblem == null ? .58 : .23), 18, 22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(31), border: Border.all(color: dark ? const Color(0x33FFFFFF) : const Color(0xCCFFFFFF), width: 2),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? [surface, surface] : const [Color(0xFFFFF9EC), Color(0xFFFFE8D2)]),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (emblem != null)
                  SizedBox(
                    height: emblemSize,
                    child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                      const Positioned(left: 30, right: 30, top: -34, bottom: -34, child: LightRays(color: Color(0xB3FFE27A))),
                      pic(emblem!, height: emblemSize),
                    ]),
                  ),
                ...children,
              ]),
            ),
          ),
          for (final left in const [true, false])
            Positioned(
              left: left ? -14 : null, right: left ? null : -14, bottom: -12, width: 56, height: 56,
              child: IgnorePointer(child: Transform.flip(flipX: !left, child: Image.asset(img('ui/popup_flower'), excludeFromSemantics: true, filterQuality: FilterQuality.medium))),
            ),
          if (mascot != null) Positioned(left: 0, right: 0, top: 0, height: pip, child: Image.asset(img('illustrations/$mascot'), excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
          if (emblem != null) ...[
            for (final left in const [true, false]) ...[
              Positioned(left: left ? c.maxWidth / 2 - 100 : null, right: left ? null : c.maxWidth / 2 - 100, top: ribbonTop - 34, child: Transform.flip(flipX: !left, child: pic('ui/popup_sprig', width: 66))),
              for (final (x, y, size) in const [(120.0, -14.0, 17.0), (112.0, -34.0, 11.0)])
                Positioned(left: left ? c.maxWidth / 2 - x - size : null, right: left ? null : c.maxWidth / 2 - x - size, top: ribbonTop + y, child: pic('ui/star_full', width: size)),
            ],
            Positioned(left: 0, right: 0, top: 0, child: Center(child: pic('ui/popup_crown', height: crown))),
          ],
          Positioned(
            left: -overhang, top: ribbonTop, width: ribbonWidth, height: ribbon,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset(img('ui/popup_ribbon'), excludeFromSemantics: true, filterQuality: FilterQuality.medium),
              Padding(
                padding: EdgeInsets.fromLTRB(ribbonWidth * (onClose == null ? .16 : .2), ribbon * .13, ribbonWidth * (onClose == null ? .16 : .2), ribbon * .4),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: Type.display.copyWith(fontSize: 31, height: 1.2, shadows: const [Shadow(color: Color(0xFF2E0458), offset: Offset(0, 2.5)), Shadow(color: Color(0x802E0458), blurRadius: 5, offset: Offset(0, 3))]))),
              ),
            ]),
          ),
          if (onClose != null)
            Positioned(
              right: -8, top: panelTop - 26,
              child: Consumer(builder: (_, ref, _) => GameIconButton('cross', size: 44, round: true, color: const Color(0xFFE8202E), label: ref.watch(stringsProvider)('close'), onTap: onClose)),
            ),
        ]);
      });
}

enum PopupTone {
  primary(Color(0xFF35A80E), Color(0xFFFFDF70)), violet(Color(0xFF8A35E0), Color(0xFFEBD4FF)), blue(Color(0xFF1470EE), Color(0xFFC4E4FF)), pink(Color(0xFFE82A72), Color(0xFFFFCFE0)), orange(Color(0xFFF57C10), Color(0xFFFFE3B0)), royal(Color(0xFF7A22D8), Color(0xFFFFC94D));

  const PopupTone(this.color, this.rim);
  final Color color, rim;
}

/// Glossy capsule button used inside popups.
class PopupButton extends StatelessWidget {
  const PopupButton(this.text, {super.key, required this.onTap, this.tone = PopupTone.primary, this.icon, this.art, this.trailing});
  final String text;
  final VoidCallback? onTap;
  final PopupTone tone;

  /// White glyph, or full-colour [art].
  final String? icon, art;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final big = tone == PopupTone.primary, height = big ? 60.0 : 52.0;
    return CandyTile(
      color: tone.color, rim: tone.rim, radius: height / 2, height: height, label: text, onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[GameIcon(icon!, size: big ? 32 : 26), const SizedBox(width: 9)],
            if (art != null) ...[Image.asset(img(art!), width: 32, excludeFromSemantics: true, filterQuality: FilterQuality.medium), const SizedBox(width: 9)],
            Text(text, style: Type.display.copyWith(fontSize: big ? 27 : 21, height: 1.15, shadows: [Shadow(color: Palette.darker(tone.color, .6), offset: const Offset(0, 2))])),
            if (trailing != null) ...[const SizedBox(width: 9), trailing!],
          ]),
        ),
      ),
    );
  }
}

/// Striped table of results; each row is (picture, label, value).
class StatTable extends StatelessWidget {
  const StatTable(this.rows, {super.key});
  final List<(String art, String label, String value)> rows;
  @override
  Widget build(BuildContext context) {
    final dark = context.colors.backdrop != null;
    final stripes = dark ? [context.colors.inset, const Color(0xFF43347A)] : const [Color(0xFFFBF6FF), Color(0xFFE9DDFB)];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
      foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: dark ? context.colors.outline : const Color(0xFFCDB4F2), width: 2)),
      child: Column(children: [
        for (final (i, (art, label, value)) in rows.indexed)
          Container(
            color: stripes[i % 2], padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(children: [
              Image.asset(img(art), width: 25, height: 25, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: context.strongStyle)),
              Text(value, style: context.strongStyle.copyWith(fontSize: 20, height: 1.1, color: dark ? context.colors.accent : const Color(0xFF43148A), fontVariations: const [FontVariation('wght', 800)])),
            ]),
          ),
      ]),
    );
  }
}

/// Final score in a crowned capsule between laurels, with a banner for a record.
class ScorePlaque extends ConsumerWidget {
  const ScorePlaque(this.score, {super.key, required this.isBest});
  final int score;
  final bool isBest;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = context.colors.backdrop != null;
    Widget laurel(bool flip) => Transform.flip(flipX: flip, child: Image.asset(img('ui/popup_laurel'), height: 58, excludeFromSemantics: true, filterQuality: FilterQuality.medium));
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        laurel(false),
        const SizedBox(width: 6),
        Stack(alignment: Alignment.topCenter, children: [
          Container(
            constraints: const BoxConstraints(minWidth: 172), height: 58, margin: EdgeInsets.only(top: 13, bottom: isBest ? 15 : 2), padding: EdgeInsets.fromLTRB(26, 4, 26, isBest ? 8 : 0), alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(29), border: Border.all(color: const Color(0xFFF5A623), width: 3), color: dark ? context.colors.inset : const Color(0xFFFFF0DF),
              boxShadow: const [BoxShadow(color: Color(0x66FFC94D), blurRadius: 14)],
            ),
            child: Text('$score', style: Type.title.copyWith(fontSize: 38, height: 1, color: dark ? context.colors.accent : const Color(0xFF6A1BC0))),
          ),
          Image.asset(img('ui/popup_crown'), width: 32, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
          if (isBest)
            Positioned(
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0xFFFF86B6), width: 1.5),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF23D85), Color(0xFFC9145C)]),
                  boxShadow: const [BoxShadow(color: Color(0x59500A2A), offset: Offset(0, 3), blurRadius: 4)],
                ),
                child: Text(ref.watch(stringsProvider)('new_best'), style: Type.onDark.copyWith(fontSize: 17)),
              ),
            ),
        ]),
        const SizedBox(width: 6),
        laurel(true),
      ]),
    );
  }
}

/// Coins won, on a dark capsule with a pile of coins at its end.
class CoinPrize extends StatelessWidget {
  const CoinPrize(this.coins, {super.key});
  final int coins;
  @override
  Widget build(BuildContext context) => Center(
        child: SizedBox(
          height: 56,
          child: Stack(alignment: Alignment.centerLeft, clipBehavior: Clip.none, children: [
            const Positioned(left: -50, right: -50, top: -22, bottom: -22, child: LightRays(color: Color(0x59FFD04D))),
            Container(
              height: 42, margin: const EdgeInsets.only(left: 26), padding: const EdgeInsets.fromLTRB(46, 0, 24, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(21), border: Border.all(color: const Color(0xFFFFC94D), width: 2.5),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5A1248), Color(0xFF7E1F5E)]),
              ),
              child: Center(widthFactor: 1, child: Text('+$coins', style: Type.onDark.copyWith(fontSize: 25, height: 1.1, color: const Color(0xFFFFE94D)))),
            ),
            Image.asset(img('ui/popup_coins'), width: 64, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
          ]),
        ),
      );
}

/// Soft beams spreading from the middle and fading out.
class LightRays extends StatelessWidget {
  const LightRays({super.key, required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _RaysPainter(color), size: Size.infinite));
}

class _RaysPainter extends CustomPainter {
  const _RaysPainter(this.color);
  final Color color;
  static const _beams = 14;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.longestSide / 2, clear = color.withValues(alpha: 0);
    // Squashed to the box, so beams fade before they reach any edge.
    canvas.translate(c.dx, c.dy);
    canvas.scale(size.width / size.longestSide, size.height / size.longestSide);
    canvas.drawCircle(Offset.zero, r, Paint()..shader = ui.Gradient.radial(Offset.zero, r, [color, clear], const [0, .7]));
    final beams = Path();
    for (var i = 0; i < _beams; i++) {
      final a = i * 2 * math.pi / _beams;
      beams.addPolygon([Offset.zero, Offset.fromDirection(a - .1, r), Offset.fromDirection(a + .1, r)], true);
    }
    canvas.drawPath(beams, Paint()..shader = ui.Gradient.radial(Offset.zero, r, [color, clear]));
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.color != color;
}

/// Screen title on a ribbon, with [art] standing on it between two copies of [side].
class RibbonBanner extends StatelessWidget {
  const RibbonBanner(this.title, {super.key, required this.art, required this.side, this.stars = false, this.leaves = false});
  final String title, art, side;
  final bool stars, leaves;
  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context), narrow = screen.width < 360, k = narrow || screen.height < 640 ? .72 : 1.0;
    final width = narrow ? 214.0 : 268 * k, ribbon = width * 190 / 700, tall = 74 * k;
    Widget pic(String name, {double? width, double? height}) => Image.asset(img(name), width: width, height: height, excludeFromSemantics: true, filterQuality: FilterQuality.medium);
    // On narrow screens the coin counter needs the stars' place.
    Widget beside(bool flip) => Column(mainAxisSize: MainAxisSize.min, children: [if (stars && !narrow) pic('ui/star_full', width: 21 * k), Transform.flip(flipX: flip, child: pic(side, height: 46 * k))]);
    return SizedBox(
      width: width, height: tall + ribbon * .9,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Positioned(left: 20, right: 20, top: -tall * .55, height: tall * 2.1, child: const LightRays(color: Color(0x8CFFF3C0))),
        if (leaves)
          for (final flip in const [false, true])
            Positioned(left: flip ? null : -14 * k, right: flip ? -14 * k : null, top: tall - ribbon * .1, child: Transform.flip(flipX: flip, child: pic('ui/ribbon_leaves', height: ribbon * 1.05))),
        Positioned(top: 0, height: tall + 6, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [beside(false), pic(art, height: tall + 6), beside(true)])),
        Positioned(
          left: 0, top: tall - ribbon * .1, width: width, height: ribbon,
          child: Stack(fit: StackFit.expand, children: [
            pic('ui/popup_ribbon'),
            Padding(
              padding: EdgeInsets.fromLTRB(width * .19, ribbon * .14, width * .19, ribbon * .34),
              child: FittedBox(child: Text(title, style: Type.display.copyWith(fontSize: 31, height: 1.15, shadows: const [Shadow(color: Color(0xFF2E0458), offset: Offset(0, 2.5))]))),
            ),
          ]),
        ),
      ]),
    );
  }
}
