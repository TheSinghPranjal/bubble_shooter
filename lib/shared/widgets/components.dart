import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../core/audio/audio_service.dart';
import '../../game_engine/models/bubble.dart';
import '../painters/bubble_painter.dart';
import '../painters/game_images.dart';
import '../theme/theme.dart';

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
  const _Slab({required this.color, required this.down, required this.child, required this.radius, this.height, this.width, this.enabled = true});
  final Color color;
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
        borderRadius: BorderRadius.circular(radius), border: Border.all(color: Palette.ink, width: 2.5),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(c, Palette.white, .25)!, c]),
        boxShadow: [BoxShadow(color: Palette.darker(c, .5), offset: Offset(0, down ? 2 : 5))],
      ),
      child: Center(widthFactor: width == null ? 1 : null, child: child),
    );
  }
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
  const GameIconButton(this.icon, {super.key, required this.onTap, required this.label, this.color = Palette.violet, this.badge = false, this.size = Metrics.iconButton});
  final String icon, label;
  final VoidCallback? onTap;
  final Color color;

  /// Red dot: something is waiting to be claimed.
  final bool badge;
  final double size;
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap, label: label,
        builder: (_, down) => Stack(clipBehavior: Clip.none, children: [
          _Slab(color: color, down: down, radius: size * .34, height: size - 5, width: size, enabled: onTap != null, child: GameIcon(icon, size: size * .54)),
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
            boxShadow: const [BoxShadow(color: Color(0x4D2B1B5A), offset: Offset(0, 5))]),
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
      Container(padding: padding, decoration: BoxDecoration(color: const Color(0xB32B1B5A), borderRadius: BorderRadius.circular(18)), child: child);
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
      Text('$prefix$amount', style: s),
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
      Image.asset(img('ui/star_full'), width: s.fontSize! * 1.3, excludeFromSemantics: true), const SizedBox(width: 4), Text(text, style: s),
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
  const GameProgressBar(this.value, {super.key, this.color = Palette.teal, this.height = 14, this.ticks = const []});
  final double value, height;
  final Color color;
  final List<double> ticks;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, c) => Container(
          height: height, width: double.infinity, clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: const Color(0xFF3D2C75), borderRadius: BorderRadius.circular(height), border: Border.all(color: Palette.ink, width: 2)),
          child: Stack(children: [
            AnimatedContainer(
                duration: const Duration(milliseconds: 300), width: c.maxWidth * value.clamp(0, 1),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(height), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Palette.white, .4)!, color]))),
            for (final t in ticks) Positioned(left: (c.maxWidth - 4) * t - 1, top: 0, bottom: 0, child: Container(width: 2, color: Palette.white)),
          ]),
        ),
      );
}

/// Background art, dimmed in dark mode.
class GameBackground extends StatelessWidget {
  const GameBackground(this.asset, {super.key});
  final String asset;
  @override
  Widget build(BuildContext context) {
    final dim = context.colors.backdrop;
    return Image.asset(asset, fit: BoxFit.cover, excludeFromSemantics: true, gaplessPlayback: true, color: dim, colorBlendMode: dim == null ? null : BlendMode.srcATop);
  }
}

/// Full-screen art, safe area, width limit for tablets and an optional title bar.
class GameScaffold extends StatelessWidget {
  const GameScaffold({super.key, required this.background, required this.child, this.title, this.trailing, this.onBack});
  final String background;
  final Widget child;
  final String? title;
  final Widget? trailing;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        GameBackground(background),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Metrics.contentWidth),
              child: Column(children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Metrics.margin, 6, Metrics.margin, 6),
                    child: Row(children: [
                      Consumer(builder: (_, ref, _) => GameIconButton('back', label: ref.watch(stringsProvider)('back'), onTap: onBack ?? () => context.canPop() ? context.pop() : context.go('/home'))),
                      const SizedBox(width: 12),
                      Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title!, style: Type.display.copyWith(fontSize: 26)))),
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

/// Panel on a scrim. Every popup in the game uses it.
Future<T?> showGameDialog<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) => showGeneralDialog<T>(
      context: context, barrierDismissible: dismissible, barrierLabel: 'dialog', barrierColor: Palette.scrim, transitionDuration: Metrics.dialog,
      pageBuilder: (c, _, _) => PopScope(canPop: dismissible, child: SafeArea(child: Center(child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: Metrics.dialogWidth), child: builder(c)),
          )))),
      transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .85, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child)),
    );

class DialogPanel extends StatelessWidget {
  const DialogPanel({super.key, required this.title, required this.children, this.onClose});
  final String title;
  final List<Widget> children;
  final VoidCallback? onClose;
  @override
  Widget build(BuildContext context) => GamePanel(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            SizedBox(width: onClose == null ? 0 : 44),
            Expanded(child: Text(title, textAlign: TextAlign.center, style: context.titleStyle)),
            if (onClose != null) Consumer(builder: (_, ref, _) => GameIconButton('cross', size: 44, color: Palette.pink, label: ref.watch(stringsProvider)('close'), onTap: onClose)),
          ]),
          const SizedBox(height: 10),
          ...children,
        ]),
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

/// Circular meter around a booster.
class ChargeRing extends StatelessWidget {
  const ChargeRing(this.value, {super.key, required this.child, this.color = Palette.gold});
  final double value;
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
      tween: Tween(end: value), duration: const Duration(milliseconds: 350), child: child, builder: (_, v, c) => CustomPaint(foregroundPainter: _RingPainter(v, color), child: c));
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, this.color);
  final double value;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (value <= 0) return;
    canvas.drawArc((Offset.zero & size).deflate(1), -math.pi / 2, value * 2 * math.pi, false, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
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
