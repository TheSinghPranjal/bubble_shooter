import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../game_engine/models/bubble.dart';
import '../../game_engine/models/level.dart';
import '../../game_engine/rules/objective_evaluator.dart';
import '../theme/theme.dart';
import 'components.dart';

String objectiveText(Translate t, LevelObjective o, int target) => t('obj_${o.type.id}', {
      'n': target, if (o.color != null) 'color': t('color_${o.color!.name}'), if (o.special != null) 'special': t('special_${o.special!.name}'),
    });

Widget _objectiveIcon(LevelObjective o, double size) => switch (o.type) {
      ObjectiveType.collectColor => BubbleWidget(Bubble.normal(o.color!), size: size),
      ObjectiveType.clearSpecial => BubbleWidget(
          Bubble(o.special!, color: BubbleColor.blue, secondColor: o.special == BubbleType.twoColor ? BubbleColor.orange : null), size: size),
      ObjectiveType.freeObstacles => BubbleWidget(const Bubble(BubbleType.stone), size: size),
      ObjectiveType.dropCount => RotatedBox(quarterTurns: 1, child: GameIcon('next', size: size, color: Palette.teal)),
      _ => _Cluster(size),
    };

/// Three small bubbles: "clear the board" and similar goals.
class _Cluster extends StatelessWidget {
  const _Cluster(this.size);
  final double size;
  @override
  Widget build(BuildContext context) {
    final s = size * .52;
    return SizedBox.square(
      dimension: size,
      child: Stack(children: [
        Positioned(left: 0, top: size * .04, child: BubbleWidget(const Bubble.normal(BubbleColor.cyan), size: s)),
        Positioned(right: 0, top: size * .04, child: BubbleWidget(const Bubble.normal(BubbleColor.blue), size: s)),
        Positioned(left: (size - s) / 2, bottom: 0, child: BubbleWidget(const Bubble.normal(BubbleColor.purple), size: s)),
      ]),
    );
  }
}

/// Objective as a full line, for previews and results.
class ObjectiveLine extends ConsumerWidget {
  const ObjectiveLine(this.objective, this.target, {super.key, this.size = 30});
  final LevelObjective objective;
  final int target;
  final double size;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _objectiveIcon(objective, size),
        const SizedBox(width: 10),
        Flexible(child: Text(objectiveText(ref.watch(stringsProvider), objective, target), style: context.strongStyle.copyWith(fontSize: 18))),
      ]);
}

/// Compact in-game counter; the HUD supplies the box around it.
class ObjectiveBadge extends ConsumerWidget {
  const ObjectiveBadge(this.objective, this.progress, {super.key});
  final LevelObjective objective;
  final ObjectiveProgress progress;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
        label: '${objectiveText(ref.watch(stringsProvider), objective, progress.target)}: ${progress.current}/${progress.target}', excludeSemantics: true,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _objectiveIcon(objective, 27), const SizedBox(height: 1), Text('${progress.current}/${progress.target}', style: Type.onDark.copyWith(height: 1.05)),
        ]),
      );
}
