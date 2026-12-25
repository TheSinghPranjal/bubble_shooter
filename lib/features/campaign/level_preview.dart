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
    // Small phones get tighter art, so Play stays in view.
    final low = MediaQuery.sizeOf(context).height < 640;
    final dark = context.colors.backdrop != null, violet = dark ? context.colors.accent : const Color(0xFF5A12B8);
    final caption = context.labelStyle.copyWith(color: violet, fontVariations: const [FontVariation('wght', 700)]);
    return DialogPanel(
      title: daily ? t('daily_challenge') : t('level', {'n': l.levelNumber}), emblem: daily ? 'ui/popup_calendar' : null,
      onClose: () => Navigator.of(context).pop(),
      children: [
        if (!daily) Center(child: StarRow(progress?.stars ?? 0, size: low ? 34 : 48, arc: true)),
        if (daily && !ref.read(saveProvider.notifier).challengeAvailable) Padding(padding: const EdgeInsets.only(top: 4), child: Text(t('challenge_done'), textAlign: TextAlign.center, style: caption)),
        SizedBox(height: low ? 4 : 8),
        Container(
          padding: EdgeInsets.fromLTRB(12, low ? 4 : 9, 12, low ? 6 : 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20), border: Border.all(color: dark ? context.colors.outline : const Color(0xFFEBCB92), width: 2),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? [context.colors.inset, context.colors.inset] : const [Color(0xFFFFEFCB), Color(0xFFF6DBA8)]),
          ),
          child: Column(children: [
            ObjectiveLine(l.objective, target, size: low ? 32 : 38),
            SizedBox(height: low ? 3 : 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
              decoration: BoxDecoration(color: dark ? const Color(0x26FFFFFF) : const Color(0xFFF6E2F2), borderRadius: BorderRadius.circular(14)),
              child: Text('${t('shots')}: ${l.shots}   ·   ${t('difficulty_${l.difficulty}')}', style: caption),
            ),
          ]),
        ),
        SizedBox(height: low ? 5 : 9),
        Row(children: [
          for (final (i, score) in [l.starTargets.twoStars, l.starTargets.threeStars].indexed) ...[
            if (i > 0) SizedBox(width: progress == null ? 22 : 8),
            Expanded(child: _ScoreCard(score, top: SizedBox(height: 25, child: FittedBox(fit: BoxFit.scaleDown, child: StarRow(i + 2, size: 25))))),
          ],
          if (progress != null) ...[
            const SizedBox(width: 8),
            Expanded(child: _ScoreCard(progress.best, top: SizedBox(height: 25, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(t('best_score'), style: caption)))))),
          ],
        ]),
        if (l.allowedBoosters.isNotEmpty) ...[
          Container(height: 1.5, margin: EdgeInsets.only(top: low ? 7 : 12, bottom: low ? 4 : 8), color: dark ? context.colors.outline : const Color(0xFFEBD3B4)),
          FittedBox(fit: BoxFit.scaleDown, child: Text(t('choose_booster'), style: caption)),
          SizedBox(height: low ? 4 : 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final b in BoosterType.values)
              if (b.projectile != null)
                BoosterButton(
                  type: b, count: save.boosters[b] ?? 0, allowed: l.allowedBoosters.contains(b), active: _arm == b, size: low ? 52 : 66,
                  onTap: l.allowedBoosters.contains(b) && (save.boosters[b] ?? 0) > 0 ? () => setState(() => _arm = _arm == b ? null : b) : null,
                ),
          ]),
        ],
        SizedBox(height: low ? 10 : 16),
        PopupButton(t('play'), icon: 'play', onTap: () => Navigator.of(context).pop(PlayRequest.level(l.id, arm: _arm))),
      ],
    );
  }
}

/// A score on a golden tile, with what it stands for on the tile's upper edge.
class _ScoreCard extends StatelessWidget {
  const _ScoreCard(this.score, {required this.top});
  final int score;
  final Widget top;
  @override
  Widget build(BuildContext context) {
    final dark = context.colors.backdrop != null;
    return Stack(alignment: Alignment.topCenter, children: [
      Container(
        margin: const EdgeInsets.only(top: 5), padding: const EdgeInsets.fromLTRB(8, 21, 8, 5), width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17), border: Border.all(color: dark ? const Color(0xFFB98A2A) : const Color(0xFFF5D272), width: 2),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? [context.colors.inset, context.colors.inset] : const [Color(0xFFFFF3C4), Color(0xFFFFE08C)]),
          boxShadow: [BoxShadow(color: dark ? const Color(0x33FFC94D) : const Color(0x80FFE27A), blurRadius: 9)],
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(grouped(score), style: context.strongStyle.copyWith(fontSize: 21, height: 1.15, fontVariations: const [FontVariation('wght', 800)]))),
      ),
      top,
    ]);
  }
}
