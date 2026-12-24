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
  static const _side = 20.0, _top = 14.0, _gap = 14.0, _tile = 104.0, _aspect = .9;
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
      background: w.background, title: t('world_${w.key}'), onBack: () => context.canPop() ? context.pop() : context.go('/worlds'),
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
              child: AnimatedScale(
                scale: down ? .94 : 1, duration: const Duration(milliseconds: 80),
                child: Container(
                  decoration: BoxDecoration(
                      color: open ? context.colors.surface : context.colors.locked, borderRadius: BorderRadius.circular(20), border: Border.all(color: isCurrent ? Palette.gold : open ? accent : Palette.grey, width: isCurrent ? 5 : 3.5),
                      boxShadow: [BoxShadow(color: isCurrent ? Palette.gold : Palette.darker(accent), offset: Offset(0, isCurrent ? 0 : 5), blurRadius: isCurrent ? 14 : 0)]),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (open) Text('${l.levelNumber}', style: context.titleStyle.copyWith(fontSize: 30, color: context.colors.onSurface(accent))) else const GameIcon('lock', size: 34),
                    if (open) StarRow(p?.stars ?? 0, size: 20),
                  ]),
                ),
              ),
            ),
          );
        },
      )),
    );
  }
}
