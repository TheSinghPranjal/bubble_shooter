import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../core/config/app_config.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import 'level_preview.dart';

class LevelSelectScreen extends ConsumerStatefulWidget {
  const LevelSelectScreen(this.worldId, {super.key});
  final int worldId;
  @override
  ConsumerState<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends ConsumerState<LevelSelectScreen> {
  static const _side = 22.0, _top = 18.0, _gap = 12.0, _tile = 90.0, _aspect = .95;
  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  /// Opens with the level to play next about a third of the way down.
  ScrollController _controller(BoxConstraints c, int index) {
    if (_scroll case final s?) return s;
    final width = c.maxWidth - _side * 2, columns = (width / (_tile + _gap)).ceil();
    final row = (width - _gap * (columns - 1)) / columns / _aspect + _gap;
    return _scroll = ScrollController(initialScrollOffset: index < 0 ? 0 : math.max(0, _top + (index ~/ columns) * row - c.maxHeight / 3));
  }

  @override
  Widget build(BuildContext context) {
    final worldId = widget.worldId;
    final t = ref.watch(stringsProvider), save = ref.watch(saveProvider), n = ref.read(saveProvider.notifier);
    final w = ref.watch(contentProvider).worlds[worldId - 1], accent = Color(w.accent), current = n.currentLevel.id;
    return GameScaffold(
      background: w.background, recolor: w.recolor, wooden: true, title: t('world_${w.key}'), onBack: () => context.canPop() ? context.pop() : context.go('/worlds'),
      trailing: Pill(child: StarCount('${save.starsIn(worldId)}/${AppConfig.levelsPerWorld * 3}')),
      child: LayoutBuilder(builder: (_, c) => GridView.builder(
        controller: _controller(c, w.levels.indexWhere((l) => l.id == current)),
        padding: const EdgeInsets.fromLTRB(_side, _top, _side, 30),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: _tile, mainAxisSpacing: _gap, crossAxisSpacing: _gap, childAspectRatio: _aspect),
        itemCount: w.levels.length,
        itemBuilder: (_, i) {
          final l = w.levels[i], open = n.isLevelUnlocked(l), p = save.levels[l.id], isCurrent = l.id == current;
          return Pressable(
            onTap: open ? () => showLevelPreview(context, ref, l) : null, label: '${t('level', {'n': l.levelNumber})}${open ? '' : ', ${t('locked')}'}',
            builder: (_, down) => ExcludeSemantics(
              child: _LevelTile(number: l.levelNumber, stars: p?.stars ?? 0, accent: accent, open: open, current: isCurrent, down: down),
            ),
          );
        },
      )),
    );
  }
}

/// Raised card with a leaf on its corner: cream when open, gold and glowing when next, slate when locked.
class _LevelTile extends StatelessWidget {
  const _LevelTile({required this.number, required this.stars, required this.accent, required this.open, required this.current, required this.down});
  final int number, stars;
  final Color accent;
  final bool open, current, down;
  @override
  Widget build(BuildContext context) {
    final dark = context.colors.backdrop != null, surface = context.colors.surface;
    final frame = current ? const Color(0xFFFFC21F) : open ? accent : const Color(0xFF7D79B0);
    final face = current
        ? const [Color(0xFFFFF3A0), Color(0xFFFFD23C)]
        : open
            ? [dark ? surface : const Color(0xFFFFFFF2), dark ? surface : const Color(0xFFFFF4CC)]
            : const [Color(0xFF7D79AC), Color(0xFF615D92)];
    final tile = Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
      Container(
        margin: EdgeInsets.only(top: down ? 3 : 0, bottom: down ? 2 : 5), padding: EdgeInsets.all(open ? 4.5 : 2.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(frame, Palette.white, .35)!, frame]),
          boxShadow: [
            if (current) const BoxShadow(color: Color(0xE6FFF06A), blurRadius: 16, spreadRadius: 3) else const BoxShadow(color: Color(0x59101E4A), offset: Offset(0, 9), blurRadius: 8),
            BoxShadow(color: current ? const Color(0xFFE08A00) : Palette.darker(frame, open ? .4 : .6), offset: Offset(0, down ? 2 : 5)),
          ],
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(open ? 17.5 : 19.5), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: face)),
          child: Center(
            child: open
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('$number', style: context.titleStyle.copyWith(fontSize: 31, height: 1.05, color: dark && !current ? context.colors.text : const Color(0xFF131E5E))),
                      StarRow(stars, size: 19),
                    ]),
                  )
                : const GameIcon('lock', size: 38, color: Color(0xFFE4E3FB)),
          ),
        ),
      ),
      Positioned(right: -4, top: -4, width: 23, height: 23, child: Image.asset(img('ui/tile_leaf'), excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
    ]);
    return AnimatedScale(scale: down ? .95 : 1, duration: const Duration(milliseconds: 80), child: current ? Bobbing(distance: 3, child: tile) : tile);
  }
}
