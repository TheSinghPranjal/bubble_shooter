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
      _ => GameIcon('classic', size: size, color: Palette.teal),
    };

/// Objective as a full line, for previews and results.
class ObjectiveLine extends ConsumerWidget {
  const ObjectiveLine(this.objective, this.target, {super.key});
  final LevelObjective objective;
  final int target;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _objectiveIcon(objective, 30),
        const SizedBox(width: 10),
        Flexible(child: Text(objectiveText(ref.watch(stringsProvider), objective, target), style: context.strongStyle.copyWith(fontSize: 18))),
      ]);
}

/// Compact in-game counter.
class ObjectiveBadge extends ConsumerWidget {
  const ObjectiveBadge(this.objective, this.progress, {super.key});
  final LevelObjective objective;
  final ObjectiveProgress progress;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
        label: '${objectiveText(ref.watch(stringsProvider), objective, progress.target)}: ${progress.current}/${progress.target}', excludeSemantics: true,
        child: Pill(
          padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _objectiveIcon(objective, 24), const SizedBox(width: 6), Text('${progress.current}/${progress.target}', style: Type.onDark),
          ]),
        ),
      );
}
