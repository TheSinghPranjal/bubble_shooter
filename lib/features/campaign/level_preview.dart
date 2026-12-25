import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../application/shooter_notifier.dart';
import '../../game_engine/boosters/booster.dart';
import '../../game_engine/models/level.dart';
import '../../game_engine/modes/shooter_engine.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../../shared/widgets/objective_badge.dart';
import '../../shared/widgets/popup.dart';
import '../gameplay/gameplay_screen.dart';

Future<void> showLevelPreview(BuildContext context, WidgetRef ref, LevelDefinition level) async {
  final request = await showGameDialog<PlayRequest>(context, builder: (_) => LevelPreviewDialog(level));
  if (request != null && context.mounted) context.push(request.location);
}

/// Objective, star targets and an optional booster for the first shot.
class LevelPreviewDialog extends ConsumerStatefulWidget {
  const LevelPreviewDialog(this.level, {super.key});
  final LevelDefinition level;
  @override
  ConsumerState<LevelPreviewDialog> createState() => _LevelPreviewDialogState();
}

class _LevelPreviewDialogState extends ConsumerState<LevelPreviewDialog> {
  BoosterType? _arm;
  @override
  Widget build(BuildContext context) {
    final l = widget.level, t = ref.watch(stringsProvider), save = ref.watch(saveProvider), daily = l.worldId == 0;
    final progress = save.levels[l.id], target = ShooterEngine.startLevel(l).progress!.target;
    return DialogPanel(
      title: daily ? t('daily_challenge') : t('level', {'n': l.levelNumber}),
      onClose: () => Navigator.of(context).pop(),
      children: [
        if (!daily) Center(child: StarRow(progress?.stars ?? 0, size: 48, arc: true)),
        if (daily && !ref.read(saveProvider.notifier).challengeAvailable) Text(t('challenge_done'), textAlign: TextAlign.center, style: context.labelStyle),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: context.colors.inset, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            ObjectiveLine(l.objective, target),
            const SizedBox(height: 6),
            Text('${t('shots')}: ${l.shots}   ·   ${t('difficulty_${l.difficulty}')}', style: context.labelStyle),
          ]),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (final (i, score) in [l.starTargets.twoStars, l.starTargets.threeStars].indexed) Column(children: [StarRow(i + 2, size: 20), Text('$score', style: context.strongStyle)]),
          if (progress != null) Column(children: [Text(t('best_score'), style: context.labelStyle), Text('${progress.best}', style: context.strongStyle)]),
        ]),
        if (l.allowedBoosters.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(t('choose_booster'), textAlign: TextAlign.center, style: context.labelStyle),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final b in BoosterType.values)
              if (b.projectile != null)
                BoosterButton(
                  type: b, count: save.boosters[b] ?? 0, allowed: l.allowedBoosters.contains(b), active: _arm == b,
                  onTap: l.allowedBoosters.contains(b) && (save.boosters[b] ?? 0) > 0 ? () => setState(() => _arm = _arm == b ? null : b) : null,
                ),
          ]),
        ],
        const SizedBox(height: 18),
        PopupButton(t('play'), icon: 'play', onTap: () => Navigator.of(context).pop(PlayRequest.level(l.id, arm: _arm))),
      ],
    );
  }
}
