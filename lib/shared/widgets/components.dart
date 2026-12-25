import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../core/audio/audio_service.dart';
import '../../game_engine/models/bubble.dart';
import '../painters/bubble_painter.dart';
import '../painters/game_images.dart';
import '../theme/theme.dart';

/// 12500 as "12,500".
String grouped(int n) => '$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

String img(String path) => 'assets/images/$path.png';

class GameIcon extends StatelessWidget {
  const GameIcon(this.name, {super.key, this.size = 26, this.color = Palette.white});
  final String name;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Image.asset(img('ui/icon_$name'), width: size, height: size, color: color, excludeFromSemantics: true, filterQuality: FilterQuality.medium);
}

/// Shared press behaviour: sound, haptic, sink animation, semantics.
class Pressable extends ConsumerStatefulWidget {
  const Pressable({super.key, required this.onTap, required this.builder, this.label, this.sound = Sfx.button});
  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool down) builder;
  final String? label;
  final Sfx sound;
  @override
  ConsumerState<Pressable> createState() => _PressableState();
}

class _PressableState extends ConsumerState<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true, enabled: widget.onTap != null, label: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.onTap == null ? null : (_) => _set(true),
          onTapCancel: () => _set(false),
          onTapUp: (_) => _set(false),
          onTap: widget.onTap == null
              ? null
              : () {
                  ref.read(audioProvider)
                    ..play(widget.sound)
                    ..haptic(Haptic.light);
                  widget.onTap!();
                },
          child: widget.builder(context, _down),
        ),
      );
}

/// Raised slab with a darker lip, used by every button.
class _Slab extends StatelessWidget {
  const _Slab({required this.color, required this.down, required this.child, required this.radius, this.height, this.width, this.enabled = true, this.rim});
  final Color color;

  /// Bright edge instead of the ink outline.
  final Color? rim;
  final bool down, enabled;
  final Widget child;
  final double radius;
  final double? height, width;
  @override
  Widget build(BuildContext context) {
    final c = enabled ? color : Palette.grey;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 60), height: height, width: width,
      margin: EdgeInsets.only(top: down ? 3 : 0, bottom: down ? 2 : 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius), border: Border.all(color: rim ?? Palette.ink, width: rim == null ? 2.5 : 3),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(c, Palette.white, .34)!, c, Palette.darker(c, .14)], stops: const [0, .55, 1]),
        boxShadow: [
          BoxShadow(color: const Color(0x59140A3A), offset: Offset(down ? 1 : 3, down ? 4 : 10), blurRadius: down ? 5 : 12),
          BoxShadow(color: Palette.darker(c, .5), offset: Offset(0, down ? 2 : 5)),
        ],
      ),
      child: CustomPaint(painter: GlossPainter(radius - 2.5), child: Center(widthFactor: width == null ? 1 : null, child: child)),
    );
  }
}

/// Raised, bright-edged button around any content: the home screen's tiles.
class CandyTile extends StatelessWidget {
  const CandyTile({super.key, required this.color, required this.rim, required this.label, required this.onTap, required this.child, this.radius = Metrics.radius, this.height, this.badge = false});
  final Color color, rim;
  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final double radius;
  final double? height;
  final bool badge;
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap, label: label,
        builder: (_, down) => Stack(clipBehavior: Clip.none, children: [
          _Slab(color: color, rim: rim, down: down, radius: radius, height: height, width: double.infinity, enabled: onTap != null, child: ExcludeSemantics(child: child)),
          if (badge) const Positioned(right: -3, top: -4, child: NoticeDot()),
        ]),
      );
}

/// Light on a moulded surface: a soft sheen, a lit upper edge and a bounce along the lower one.
class GlossPainter extends CustomPainter {
  const GlossPainter(this.radius);
  final double radius;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size, shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.save();
    canvas.clipRRect(shape);
    canvas.drawRect(rect, Paint()..shader = ui.Gradient.radial(Offset(size.width * .28, -size.height * .1), size.height * 1.1, const [Color(0x4DFFFFFF), Color(0x00FFFFFF)], const [0, 1], TileMode.clamp,
        // Stretched sideways, so wide buttons get a wide sheen.
        (Matrix4.translationValues(size.width * .28, 0, 0)..scaleByDouble(math.max(1, size.width / size.height * .6), 1, 1, 1)..translateByDouble(-size.width * .28, 0, 0, 1)).storage));
    canvas.drawRRect(shape.deflate(1), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, const [Color(0xA6FFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x38FFFFFF)], const [0, .4, .75, 1]));
    canvas.restore();
  }

  @override
  bool shouldRepaint(GlossPainter old) => old.radius != radius;
}

class GameButton extends StatelessWidget {
  const GameButton(this.text, {super.key, required this.onTap, this.color = Palette.tangerine, this.icon, this.trailing, this.expand = true, this.height = Metrics.button});
  final String text;
  final VoidCallback? onTap;
  final Color color;
  final String? icon;
  final Widget? trailing;
  final bool expand;
  final double height;
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        builder: (_, down) => _Slab(
          color: color, down: down, radius: height * .42, height: height - 5, width: expand ? double.infinity : null, enabled: onTap != null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[GameIcon(icon!, size: 24), const SizedBox(width: 8)],
                Text(text, style: Type.onDark.copyWith(fontSize: 19, shadows: const [Shadow(color: Color(0x802B1B5A), offset: Offset(0, 1.5))])),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              ]),
            ),
          ),
        ),
      );
}

class GameIconButton extends StatelessWidget {
  const GameIconButton(this.icon, {super.key, required this.onTap, required this.label, this.color = Palette.violet, this.badge = false, this.round = false, this.size = Metrics.iconButton});
  final String icon, label;
  final VoidCallback? onTap;
  final Color color;

  /// Red dot: something is waiting to be claimed.
  final bool badge, round;
  final double size;
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap, label: label,
        builder: (_, down) => Stack(clipBehavior: Clip.none, children: [
          _Slab(color: color, down: down, radius: size * (round ? .5 : .34), height: round ? size : size - 5, width: size, rim: round ? Color.lerp(color, Palette.white, .75) : null, enabled: onTap != null, child: GameIcon(icon, size: size * .54)),
          if (badge) const Positioned(right: -3, top: -4, child: NoticeDot()),
        ]),
      );
}

class NoticeDot extends StatelessWidget {
  const NoticeDot({super.key});
  @override
  Widget build(BuildContext context) => Container(
      width: 16, height: 16, decoration: BoxDecoration(color: const Color(0xFFFF3B4E), shape: BoxShape.circle, border: Border.all(color: Palette.white, width: 2.5)));
}

class GamePanel extends StatelessWidget {
  const GamePanel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color});
  final Widget child;
  final EdgeInsets padding;

  /// Defaults to the theme's surface.
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
            color: color ?? context.colors.surface, borderRadius: BorderRadius.circular(Metrics.radius), border: Border.all(color: context.colors.outline, width: 2.5),
            boxShadow: const [BoxShadow(color: Color(0x4D140A3A), offset: Offset(4, 12), blurRadius: 18), BoxShadow(color: Color(0x4D2B1B5A), offset: Offset(0, 5))]),
        child: child,
      );
}

/// Dark rounded chip for values over artwork.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.child, this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) =>
      Container(padding: padding, decoration: BoxDecoration(color: const Color(0xE6231F6B), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0x596A5AD8), width: 1.5)), child: child);
}

/// Digits or capitals centred on the line's middle. The typeface keeps room for Hindi signs, so plain [Text] sits too high beside a picture.
class MidText extends StatelessWidget {
  const MidText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;
  // Half the cap height, and how far the baseline lies below the middle of a line of height 1.
  static const _halfCap = 0.301, _baseline = 0.173;
  @override
  Widget build(BuildContext context) => Transform.translate(offset: Offset(0, style.fontSize! * (_halfCap - style.height! * _baseline)), child: Text(text, style: style));
}

/// Leafy wooden board carrying a screen's title.
class WoodenSign extends StatelessWidget {
  const WoodenSign(this.title, {super.key, required this.art, required this.height});
  final String title, art;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: FittedBox(
          child: SizedBox(
            width: 520, height: 200,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset(img(art), excludeFromSemantics: true, filterQuality: FilterQuality.medium),
              Padding(
                padding: const EdgeInsets.fromLTRB(100, 52, 100, 42),
                child: FittedBox(child: Text(title, style: Type.display.copyWith(fontSize: 80, height: 1.15, color: const Color(0xFFFFF6E0), shadows: const [Shadow(color: Color(0xFF3E1404), offset: Offset(0, 6))]))),
              ),
            ]),
          ),
        ),
      );
}

class CoinAmount extends StatelessWidget {
  const CoinAmount(this.amount, {super.key, this.style, this.prefix = ''});
  final int amount;
  final TextStyle? style;
  final String prefix;
  @override
  Widget build(BuildContext context) {
    final s = style ?? context.strongStyle;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Image.asset(img('ui/coin'), width: s.fontSize! * 1.3, excludeFromSemantics: true),
      const SizedBox(width: 5),
      MidText('$prefix${grouped(amount)}', style: s),
    ]);
  }
}

/// Current balance; opens the shop.
class CoinDisplay extends ConsumerWidget {
  const CoinDisplay({super.key, this.tappable = true});
  final bool tappable;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Pressable(
        onTap: tappable ? () => context.push('/shop') : null, label: ref.watch(stringsProvider)('shop'),
        builder: (_, _) => Pill(child: CoinAmount(ref.watch(coinsProvider), style: Type.onDark)),
      );
}

/// "12/60" beside the drawn star, since the typeface has no star glyph.
class StarCount extends StatelessWidget {
  const StarCount(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final s = style ?? Type.onDark;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Image.asset(img('ui/star_full'), width: s.fontSize! * 1.3, excludeFromSemantics: true), const SizedBox(width: 4), MidText(text, style: s),
    ]);
  }
}

class StarRow extends StatelessWidget {
  const StarRow(this.stars, {super.key, this.size = 22, this.arc = false});
  final int stars;
  final double size;
  final bool arc;
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$stars / 3',
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: EdgeInsets.only(bottom: arc && i == 1 ? size * .22 : 0),
              child: Image.asset(img(i < stars ? 'ui/star_full' : 'ui/star_empty'), width: arc && i == 1 ? size * 1.2 : size, excludeFromSemantics: true),
            ),
        ]),
      );
}

class GameProgressBar extends StatelessWidget {
  const GameProgressBar(this.value, {super.key, this.color = Palette.teal, this.height = 14});
  final double value, height;
  final Color color;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, c) => Container(
          height: height, width: double.infinity, clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: const Color(0xFF45228F), borderRadius: BorderRadius.circular(height), border: Border.all(color: Palette.ink, width: 2)),
          child: Stack(children: [
            AnimatedContainer(
                duration: const Duration(milliseconds: 300), width: c.maxWidth * value.clamp(0, 1),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(height), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Palette.white, .4)!, color]))),
          ]),
        ),
      );
}

/// World art in the world's own colours. [dim] is laid over it.
class WorldArt extends StatelessWidget {
  const WorldArt(this.asset, {super.key, required this.recolor, this.dim, this.fit = BoxFit.contain, this.alignment = Alignment.center});
  final String asset;
  final List<double>? recolor;
  final Color? dim;
  final BoxFit fit;
  final Alignment alignment;
  @override
  Widget build(BuildContext context) {
    final m = recolor;
    if (m == null) {
      return Image.asset(asset, fit: fit, alignment: alignment, excludeFromSemantics: true, gaplessPlayback: true, filterQuality: FilterQuality.medium, color: dim, colorBlendMode: dim == null ? null : BlendMode.srcATop);
    }
    final a = dim?.a ?? 0, over = [dim?.r ?? 0.0, dim?.g ?? 0.0, dim?.b ?? 0.0];
    // As a decoration the filter is part of drawing the picture, without an extra layer each frame.
    return DecoratedBox(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(asset), fit: fit, alignment: alignment, filterQuality: FilterQuality.medium,
          colorFilter: ColorFilter.matrix([
            for (var r = 0; r < 3; r++) ...[for (var c = 0; c < 3; c++) m[r * 3 + c] * (1 - a), 0, over[r] * a * 255],
            0, 0, 0, 1, 0,
          ]),
        ),
      ),
    );
  }
}

/// Background art, dimmed in dark mode, with moving water light over it.
class GameBackground extends StatelessWidget {
  const GameBackground(this.asset, {super.key, this.light = 1, this.recolor});
  final String asset;
  final List<double>? recolor;

  /// The castle stands right of the middle; narrow screens keep it whole.
  Alignment get _alignment => asset.endsWith('campaign_home.webp') ? const Alignment(.7, 0) : asset.endsWith('shop.webp') ? Alignment.bottomCenter : Alignment.center;

  /// Strength of the moving light and vignette.
  final double light;
  @override
  Widget build(BuildContext context) {
    final dim = context.colors.backdrop;
    return Stack(fit: StackFit.expand, children: [
      WorldArt(asset, recolor: recolor, dim: dim, fit: BoxFit.cover, alignment: _alignment),
      _Caustics(strength: light * (dim == null ? 1 : .6)),
    ]);
  }
}

class _Caustics extends ConsumerStatefulWidget {
  const _Caustics({required this.strength});
  final double strength;
  @override
  ConsumerState<_Caustics> createState() => _CausticsState();
}

class _CausticsState extends ConsumerState<_Caustics> with SingleTickerProviderStateMixin {
  /// Slow light needs no more than 30 frames a second.
  static const _fps = 30;
  late final Ticker _ticker = createTicker((t) => _frame.value = t.inMicroseconds * _fps ~/ Duration.microsecondsPerSecond);
  final _frame = ValueNotifier(0);

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The splash screen shows a background before shaders have loaded.
    final shader = ref.watch(bootProvider.select((b) => b.value?.images.causticsShader));
    final still = shader == null || ref.watch(settingsProvider.select((s) => s.reducedMotion)) || MediaQuery.disableAnimationsOf(context);
    if (still) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
    if (shader == null) return const SizedBox();
    return RepaintBoundary(child: CustomPaint(painter: _CausticsPainter(shader, _frame, widget.strength)));
  }
}

class _CausticsPainter extends CustomPainter {
  _CausticsPainter(this.shader, this.frame, this.strength) : super(repaint: frame);
  final ui.FragmentShader shader;
  final ValueNotifier<int> frame;
  final double strength;
  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, v) in [size.width, size.height, frame.value / _CausticsState._fps, strength].indexed) {
      shader.setFloat(i, v);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_CausticsPainter old) => old.strength != strength || old.shader != shader;
}

/// Full-screen art, safe area, width limit for tablets and an optional title bar.
class GameScaffold extends StatelessWidget {
  const GameScaffold({super.key, required this.background, required this.child, this.title, this.trailing, this.onBack, this.wooden = false, this.banner, this.recolor, this.backdrop, this.light = 1});
  final String background;
  final List<double>? recolor;
  final Widget child;
  final String? title;
  final Widget? trailing;
  final VoidCallback? onBack;

  /// Title on a leafy plank.
  final bool wooden;

  /// Strength of the moving light over the background.
  final double light;

  /// Full-screen art between the background and the content.
  final Widget? backdrop;

  /// Replaces the title text; it may reach below the buttons on either side.
  final Widget? banner;
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        GameBackground(background, recolor: recolor, light: light),
        ?backdrop,
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Metrics.contentWidth),
              child: Column(children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Metrics.margin, 6, Metrics.margin, 6),
                    child: _Bar(banner: banner, children: [
                      Consumer(builder: (_, ref, _) => GameIconButton('back', label: ref.watch(stringsProvider)('back'), onTap: onBack ?? () => context.canPop() ? context.pop() : context.go('/home'))),
                      SizedBox(width: wooden ? 6 : 12),
                      if (banner != null) const Spacer() else Expanded(child: wooden ? _Plank(title!) : FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title!, style: Type.display.copyWith(fontSize: 26)))),
                      const SizedBox(width: 8),
                      trailing ?? const CoinDisplay(),
                    ]),
                  ),
                Expanded(child: child),
              ]),
            ),
          ),
        ),
      ]);
}

/// Buttons at either side, with an optional taller banner between and below them.
class _Bar extends StatelessWidget {
  const _Bar({required this.banner, required this.children});
  final Widget? banner;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final row = Row(children: children);
    return banner == null ? row : Stack(alignment: Alignment.topCenter, children: [IgnorePointer(child: banner), row]);
  }
}

class _Plank extends StatelessWidget {
  const _Plank(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 60,
        child: FittedBox(
          child: SizedBox(
            width: 480, height: 134,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset(img('ui/title_plank'), excludeFromSemantics: true, filterQuality: FilterQuality.medium),
              Padding(
                padding: const EdgeInsets.fromLTRB(56, 24, 56, 26),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: Type.display.copyWith(fontSize: 56, height: 1.2, shadows: const [Shadow(color: Color(0xFF3E1404), offset: Offset(0, 5))]))),
              ),
            ]),
          ),
        ),
      );
}

/// Panel on a scrim. Every popup in the game uses it.
Future<T?> showGameDialog<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) => showGeneralDialog<T>(
      context: context, barrierDismissible: dismissible, barrierLabel: 'dialog', barrierColor: Palette.scrim, transitionDuration: Metrics.dialog,
      pageBuilder: (c, _, _) => PopScope(canPop: dismissible, child: SafeArea(child: Center(child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: Metrics.dialogWidth), child: builder(c)),
          )))),
      transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .85, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child)),
    );

/// A label with its value at the far end, on panels.
class StatLine extends StatelessWidget {
  const StatLine(this.label, this.value, {super.key});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [Expanded(child: Text(label, style: context.bodyStyle)), Text(value, style: context.strongStyle)]),
      );
}

/// One bubble as a widget, for menus, objectives and previews.
class BubbleWidget extends ConsumerWidget {
  const BubbleWidget(this.bubble, {super.key, this.size = 36});
  final Bubble bubble;
  final double size;
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      CustomPaint(size: Size.square(size), painter: _BubbleWidgetPainter(bubble, ref));
}

class _BubbleWidgetPainter extends CustomPainter {
  _BubbleWidgetPainter(this.bubble, WidgetRef ref) : images = ref.watch(imagesProvider), marks = ref.watch(settingsProvider.select((s) => s.colorblind));
  final Bubble bubble;
  final GameImages images;
  final bool marks;
  @override
  void paint(Canvas canvas, Size size) => BubblePainter.paint(canvas, size.center(Offset.zero), size.width / 2 * .96, bubble, images, marks: marks);
  @override
  bool shouldRepaint(_BubbleWidgetPainter old) => old.bubble != bubble || old.marks != marks;
}

/// Meter running around a booster tile.
class ChargeRing extends StatelessWidget {
  const ChargeRing(this.value, {super.key, required this.child, required this.radius, this.color = Palette.gold});
  final double value, radius;
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
      tween: Tween(end: value), duration: const Duration(milliseconds: 350), child: child, builder: (_, v, c) => CustomPaint(foregroundPainter: _RingPainter(v, color, radius), child: c));
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, this.color, this.radius);
  final double value, radius;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (value <= 0) return;
    // Two halves, so the meter starts at the top centre and runs clockwise.
    final r = Radius.circular(radius), w = size.width - 1, h = size.height - 1, mid = size.width / 2;
    final outline = Path()
      ..moveTo(mid, 1)
      ..lineTo(w - radius, 1)
      ..arcToPoint(Offset(w, 1 + radius), radius: r)
      ..lineTo(w, h - radius)
      ..arcToPoint(Offset(w - radius, h), radius: r)
      ..lineTo(1 + radius, h)
      ..arcToPoint(Offset(1, h - radius), radius: r)
      ..lineTo(1, 1 + radius)
      ..arcToPoint(Offset(1 + radius, 1), radius: r)
      ..close();
    final metric = outline.computeMetrics().first;
    canvas.drawPath(metric.extractPath(0, metric.length * value.clamp(0, 1)), Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.radius != radius;
}

/// Gentle floating motion for characters; still when motion is reduced.
class Bobbing extends ConsumerStatefulWidget {
  const Bobbing({super.key, required this.child, this.distance = 8});
  final Widget child;
  final double distance;
  @override
  ConsumerState<Bobbing> createState() => _BobbingState();
}

class _BobbingState extends ConsumerState<Bobbing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = ref.watch(settingsProvider.select((s) => s.reducedMotion)) || MediaQuery.disableAnimationsOf(context);
    if (still) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
    return AnimatedBuilder(animation: _c, child: widget.child, builder: (_, c) => Transform.translate(offset: Offset(0, -widget.distance * Curves.easeInOut.transform(_c.value)), child: c));
  }
}
