import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../core/config/app_config.dart';
import '../../data/models/content.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';

/// Floating islands on a winding path, world 1 at the bottom.
class WorldMapScreen extends ConsumerStatefulWidget {
  const WorldMapScreen({super.key});
  @override
  ConsumerState<WorldMapScreen> createState() => _WorldMapScreenState();
}

class _WorldMapScreenState extends ConsumerState<WorldMapScreen> {
  static const _bottom = 104.0;
  late final int _current = ref.read(saveProvider.notifier).currentLevel.worldId;
  ScrollController? _scroll;

  /// Worlds near the screen; only these are built.
  (int, int) _shown = (0, 0);

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(stringsProvider), worlds = ref.watch(contentProvider).worlds;
    return GameScaffold(
      background: 'assets/images/backgrounds/background_world_map.webp', wooden: true, title: t('world_map'),
      child: LayoutBuilder(builder: (_, c) {
        // Far enough apart that the golden halo clears the name plate above it.
        final size = math.min(c.maxWidth * .7, 300.0), step = size * .82, wide = c.maxWidth >= Metrics.contentWidth;
        final height = (worlds.length - 1) * step + _bottom + size * WorldIsland.label + 14;
        double side(int i) => math.sin(i * 1.75 + .35);
        // Middle of each island's label.
        Offset at(int i) => Offset(c.maxWidth / 2 + (c.maxWidth - size) * .46 * side(i), height - _bottom - i * step);
        bool open(int i) => ref.read(saveProvider.notifier).isWorldUnlocked(worlds[i].id);
        // The offset counts from the bottom. A margin of one island either way hides the edges.
        (int, int) near(double offset) => (
              ((offset - _bottom - size) / step).floor().clamp(0, worlds.length - 1),
              ((offset + c.maxHeight - _bottom + size) / step).ceil().clamp(0, worlds.length - 1),
            );
        final scroll = _scroll ??= ScrollController(initialScrollOffset: math.max(0, (_current - 2) * step));
        _shown = near(scroll.hasClients ? scroll.offset : scroll.initialScrollOffset.clamp(0, math.max(0, height - c.maxHeight)));
        final (first, last) = _shown;
        return NotificationListener<ScrollUpdateNotification>(
          onNotification: (_) {
            if (near(scroll.offset) != _shown) setState(() {});
            return false;
          },
          child: SingleChildScrollView(
          controller: scroll, reverse: true,
          child: SizedBox(
            height: height, width: c.maxWidth,
            child: Stack(clipBehavior: Clip.none, children: [
              for (var i = first; i <= last; i++)
                Positioned(
                  left: side(i) > 0 ? (wide ? 0 : -size * .1) : null, right: side(i) > 0 ? null : (wide ? 0 : -size * .1), top: at(i).dy - step * (i.isEven ? .72 : .5), width: size * (i.isEven ? .46 : .38),
                  child: ExcludeSemantics(child: Image.asset(i % 5 == 3 ? 'assets/images/worlds/islet_castle.webp' : 'assets/images/worlds/islet.webp', filterQuality: FilterQuality.medium)),
                ),
              // Far islands first, so each path runs down behind the island it leads to.
              for (var i = last; i >= first; i--) ...[
                Positioned(left: at(i).dx - size / 2, top: at(i).dy - size * WorldIsland.label, width: size, height: size + 20, child: WorldIsland(worlds[i], size: size, current: worlds[i].id == _current)),
                if (i > 0)
                  Positioned.fill(
                    child: IgnorePointer(child: CustomPaint(painter: _PathPainter(at(i) + Offset(0, open(i) ? 27 : 17), at(i - 1) - Offset(0, size * .12), side(i) > side(i - 1) ? 1 : -1, reached: i < _current))),
                  ),
              ],
            ]),
          ),
        ));
      }),
    );
  }
}

/// Sandy walkway with stepping stones; the stones turn gold once walked.
class _PathPainter extends CustomPainter {
  const _PathPainter(this.from, this.to, this.sway, {required this.reached});
  final Offset from, to;
  final double sway;
  final bool reached;
  @override
  void paint(Canvas canvas, Size size) {
    final h = to.dy - from.dy, path = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(from.dx + sway * 74, from.dy + h * .42, to.dx - sway * 74, to.dy - h * .42, to.dx, to.dy);
    void stroke(double width, Color color, [Offset shift = Offset.zero]) => canvas.drawPath(path.shift(shift), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color);
    stroke(27, const Color(0xFF8A5428), const Offset(0, 6));
    stroke(27, const Color(0xFFD9994A));
    stroke(21, const Color(0xFFF6CF86));
    final metric = path.computeMetrics().first;
    for (var d = 17.0; d < metric.length - 6; d += 31) {
      final p = metric.getTangentForOffset(d)!.position;
      if (reached) canvas.drawOval(Rect.fromCenter(center: p, width: 24, height: 17), Paint()..color = const Color(0x80FFF27A));
      canvas.drawOval(Rect.fromCenter(center: p + const Offset(0, 1.8), width: 17, height: 11), Paint()..color = reached ? const Color(0xFFC87A00) : const Color(0xFFB08A5A));
      canvas.drawOval(Rect.fromCenter(center: p, width: 17, height: 11), Paint()..color = reached ? Palette.gold : const Color(0xFFE6F4E4));
      canvas.drawOval(Rect.fromCenter(center: p - const Offset(2, 1.8), width: 8, height: 3.5), Paint()..color = const Color(0xCCFFFFFF));
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) => old.from != from || old.to != to || old.reached != reached;
}

/// One world: its island, a name plate on the front edge, and a lock or a golden halo.
class WorldIsland extends ConsumerWidget {
  const WorldIsland(this.world, {super.key, required this.size, required this.current});
  final WorldDefinition world;
  final double size;
  final bool current;

  /// Height of the name plate's middle, as a share of the island's size.
  static const label = .715;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), save = ref.watch(saveProvider), open = ref.read(saveProvider.notifier).isWorldUnlocked(world.id);
    final name = t('world_${world.key}'), accent = Color(world.accent), halo = size * .64;
    final plate = Container(
      constraints: BoxConstraints(maxWidth: size * .78), padding: const EdgeInsets.fromLTRB(16, 3, 16, 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(current ? 15 : 19), border: Border.all(color: current ? const Color(0xFFFFE14D) : open ? Palette.white : const Color(0xFFFFDCC0), width: current ? 3 : 2.5),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: open ? [accent, Palette.darker(accent, .32)] : const [Color(0xFF4B2A9C), Color(0xFF341A78)]),
        boxShadow: [if (current) const BoxShadow(color: Color(0xCCFFE94D), blurRadius: 14) else const BoxShadow(color: Color(0x66140A3A), offset: Offset(0, 4), blurRadius: 6)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text('${world.id}. $name', style: Type.onDark.copyWith(fontSize: 18, shadows: const [Shadow(color: Color(0x80140A3A), offset: Offset(0, 1.5))]))),
        if (open) StarCount('${save.starsIn(world.id)}/${AppConfig.levelsPerWorld * 3}', style: Type.onDark.copyWith(fontSize: 14.5)),
      ]),
    );
    final island = SizedBox.square(dimension: size, child: WorldArt(world.island, recolor: world.recolor));
    return Pressable(
      onTap: open ? () => context.push('/worlds/${world.id}') : null, label: open ? name : '$name, ${t('locked')}',
      builder: (_, down) => ExcludeSemantics(
        child: AnimatedScale(
          scale: down ? .96 : 1, duration: const Duration(milliseconds: 80),
          child: Stack(clipBehavior: Clip.none, children: [
            if (current)
              Positioned(
                left: (size - halo) / 2, top: size * .06, width: halo, height: halo,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6CC8FF), Color(0xFFE4F8FF)]), border: Border.fromBorderSide(BorderSide(color: Color(0xFFFFE14D), width: 5)),
                    boxShadow: [BoxShadow(color: Color(0xE6FFE94D), blurRadius: 26, spreadRadius: 4)],
                  ),
                ),
              ),
            island,
            if (!open)
              Positioned(
                left: (size - 84) / 2, top: size * .44 - 42, width: 84, height: 84,
                child: const DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0xE61B1250), Color(0xB31B1250), Color(0x001B1250)], stops: [0, .55, 1])),
                  child: Center(child: GameIcon('lock', size: 46)),
                ),
              ),
            // Centred on [label], whatever the plate's height.
            Positioned(left: 0, right: 0, top: size * label, child: FractionalTranslation(translation: const Offset(0, -.5), child: Center(child: plate))),
          ]),
        ),
      ),
    );
  }
}
