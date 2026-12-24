import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../core/config/app_config.dart';
import '../../data/models/content.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';

/// Sixteen islands on a winding path, world 1 at the bottom.
class WorldMapScreen extends ConsumerStatefulWidget {
  const WorldMapScreen({super.key});
  @override
  ConsumerState<WorldMapScreen> createState() => _WorldMapScreenState();
}

class _WorldMapScreenState extends ConsumerState<WorldMapScreen> {
  static const _step = 178.0;
  late final int _current = ref.read(saveProvider.notifier).currentLevel.worldId;
  late final _scroll = ScrollController(initialScrollOffset: math.max(0, (_current - 2) * _step));

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(stringsProvider), worlds = ref.watch(contentProvider).worlds;
    return GameScaffold(
      background: 'assets/images/backgrounds/background_world_map.webp', title: t('world_map'),
      child: LayoutBuilder(builder: (_, c) {
        final height = worlds.length * _step + 60;
        Offset at(int i) => Offset(c.maxWidth * (.5 + .23 * math.sin(i * 1.35)), height - 100 - i * _step);
        return SingleChildScrollView(
          controller: _scroll, reverse: true,
          child: SizedBox(
            height: height, width: c.maxWidth,
            child: Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _PathPainter([for (var i = 0; i < worlds.length; i++) at(i)], _current))),
              for (final (i, w) in worlds.indexed) Positioned(left: at(i).dx - 90, top: at(i).dy - 74, width: 180, child: WorldCard(w, current: w.id == _current)),
            ]),
          ),
        );
      }),
    );
  }
}

class _PathPainter extends CustomPainter {
  const _PathPainter(this.points, this.reached);
  final List<Offset> points;
  final int reached;
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i], mid = (a.dy + b.dy) / 2;
      final metric = (Path()
            ..moveTo(a.dx, a.dy)
            ..cubicTo(a.dx, mid, b.dx, mid, b.dx, b.dy))
          .computeMetrics()
          .first;
      final paint = Paint()..color = i < reached ? Palette.gold : const Color(0xCCFFFFFF);
      for (var d = 0.0; d < metric.length; d += 19) {
        canvas.drawCircle(metric.getTangentForOffset(d)!.position, 5.5, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) => old.points.first != points.first || old.reached != reached;
}

class WorldCard extends ConsumerWidget {
  const WorldCard(this.world, {super.key, required this.current});
  final WorldDefinition world;
  final bool current;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), save = ref.watch(saveProvider), open = ref.read(saveProvider.notifier).isWorldUnlocked(world.id);
    final name = t('world_${world.key}');
    Widget art = Image.asset(world.medallion, width: 112, height: 112, fit: BoxFit.cover, excludeFromSemantics: true);
    if (!open) art = ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xB35A5480), BlendMode.srcATop), child: art);
    return Pressable(
      onTap: open ? () => context.push('/worlds/${world.id}') : null, label: open ? name : '$name, ${t('locked')}',
      builder: (_, down) => ExcludeSemantics(
        child: Transform.scale(
          scale: down ? .95 : 1,
          child: Column(children: [
            Stack(alignment: Alignment.center, children: [
              Container(
                decoration: BoxDecoration(
                    shape: BoxShape.circle, border: Border.all(color: current ? Palette.gold : open ? Palette.white : Palette.grey, width: 5),
                    boxShadow: [BoxShadow(color: current ? Palette.gold : const Color(0x552B1B5A), blurRadius: current ? 18 : 0, offset: Offset(0, current ? 0 : 6))]),
                child: ClipOval(child: art),
              ),
              if (!open) const GameIcon('lock', size: 44),
            ]),
            Transform.translate(
              offset: const Offset(0, -14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                decoration: BoxDecoration(color: open ? Color(world.accent) : Palette.grey, borderRadius: BorderRadius.circular(14), border: Border.all(color: Palette.white, width: 2)),
                child: Column(children: [
                  FittedBox(child: Text('${world.id}. $name', style: Type.onDark)),
                  if (open) StarCount('${save.starsIn(world.id)}/${AppConfig.levelsPerWorld * 3}', style: Type.label.copyWith(color: Palette.white)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
