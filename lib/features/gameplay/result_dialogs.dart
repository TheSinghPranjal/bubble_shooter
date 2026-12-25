import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../application/shooter_notifier.dart';
import '../../core/audio/audio_service.dart';
import '../../game_engine/boosters/booster.dart';
import '../../game_engine/modes/shooter_state.dart';
import '../../game_engine/rules/mode_rules.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../../shared/widgets/objective_badge.dart';
import '../../shared/widgets/popup.dart';

enum ResultChoice { next, retry, leave, resume }

/// Shows the right ending. A run out of shots is only closed once the player declines to continue.
Future<ResultChoice?> showShooterResult(BuildContext context, WidgetRef ref, ShooterState s) async {
  final audio = ref.read(audioProvider);
  final campaign = s.levelId != null;
  if (campaign && s.status != SessionStatus.won) {
    audio.play(Sfx.levelFailed);
    final choice = await showGameDialog<ResultChoice>(context, dismissible: false, builder: (_) => FailedDialog(s));
    if (choice != ResultChoice.resume) ref.read(saveProvider.notifier).finishShooter(s);
    return choice;
  }
  final result = ref.read(saveProvider.notifier).finishShooter(s);
  audio.play(s.status == SessionStatus.won ? Sfx.levelComplete : Sfx.levelFailed);
  final choice = await showGameDialog<ResultChoice>(context, dismissible: false, builder: (_) => campaign ? VictoryDialog(s, result) : ArcadeResultDialog(s, result));
  if (result.unlockedWorld != null && context.mounted) {
    await showGameDialog<void>(context, builder: (_) => WorldCompleteDialog(result.unlockedWorld!));
  }
  return choice;
}

class VictoryDialog extends ConsumerWidget {
  const VictoryDialog(this.s, this.r, {super.key});
  final ShooterState s;
  final RunResult r;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), content = ref.watch(contentProvider), hasNext = content.next(content.level(s.levelId!)!) != null;
    void close(ResultChoice c) => Navigator.of(context).pop(c);
    return Stack(clipBehavior: Clip.none, children: [
      DialogPanel(title: t('victory'), mascot: 'pip_cheer', children: [
        Center(child: RevealingStars(r.stars)),
        ScorePlaque(s.score, isBest: r.isNewBest),
        const SizedBox(height: 10),
        StatTable([
          ('ui/dock_event', t('best_score'), '${r.best}'),
          ('ui/stat_target', t('shots_left'), '${s.shotsLeft}'),
          ('ui/stat_popped', t('popped'), '${s.stats.popped}'),
          ('ui/stat_dropped', t('dropped'), '${s.stats.dropped}'),
        ]),
        const SizedBox(height: 8),
        CoinPrize(r.coins),
        const SizedBox(height: 8),
        if (hasNext) ...[PopupButton(t('next_level'), icon: 'next', onTap: () => close(ResultChoice.next)), const SizedBox(height: 6)],
        Row(children: [
          Expanded(child: PopupButton(t('replay'), icon: 'restart', tone: PopupTone.violet, onTap: () => close(ResultChoice.retry))),
          const SizedBox(width: 10),
          Expanded(child: _LeaveButton(s, onTap: () => close(ResultChoice.leave))),
        ]),
      ]),
      const Positioned.fill(child: IgnorePointer(child: Confetti())),
    ]);
  }
}

/// Back to the map, or home after the daily challenge.
class _LeaveButton extends ConsumerWidget {
  const _LeaveButton(this.s, {required this.onTap});
  final ShooterState s;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), daily = s.rules.mode == GameMode.daily;
    return PopupButton(t(daily ? 'home' : 'map'), icon: daily ? 'home' : null, art: daily ? null : 'ui/popup_map', tone: PopupTone.blue, onTap: onTap);
  }
}

class FailedDialog extends ConsumerWidget {
  const FailedDialog(this.s, {super.key});
  final ShooterState s;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), price = ref.watch(contentProvider).continuePrice, game = ref.read(shooterProvider.notifier);
    final owned = ref.watch(inventoryProvider)[BoosterType.extraShots] ?? 0, p = s.progress!;
    final canContinue = s.status == SessionStatus.outOfShots;
    void close(ResultChoice c) => Navigator.of(context).pop(c);
    return DialogPanel(title: t(canContinue ? 'out_of_shots' : 'overflow'), mascot: 'pip_sad', children: [
      ObjectiveLine(s.objective!, p.target),
      const SizedBox(height: 8),
      GameProgressBar(p.fraction, height: 20, color: const Color(0xFF2FC46A)),
      const SizedBox(height: 4),
      Text('${p.current} / ${p.target}', textAlign: TextAlign.center, style: context.strongStyle),
      const SizedBox(height: 8),
      StatTable([('ui/stat_target', t('shots_left'), '${s.shotsLeft}'), ('ui/star_full', t('score'), '${s.score}')]),
      const SizedBox(height: 14),
      if (canContinue) ...[
        // Extra shots are only ever spent by tapping here.
        if (game.canUse(BoosterType.extraShots))
          PopupButton('${t('use_extra_shots')} ($owned)', tone: PopupTone.orange, onTap: () => game.useExtraShots() ? close(ResultChoice.resume) : null)
        else
          PopupButton(t('buy_extra_shots'), tone: PopupTone.orange, trailing: CoinAmount(price, style: Type.onDark.copyWith(fontSize: 21)),
              onTap: ref.watch(coinsProvider) >= price ? () => game.buyExtraShots() ? close(ResultChoice.resume) : null : null),
        const SizedBox(height: 6),
      ],
      PopupButton(t('try_again'), icon: 'restart', onTap: () => close(ResultChoice.retry)),
      const SizedBox(height: 6),
      _LeaveButton(s, onTap: () => close(ResultChoice.leave)),
    ]);
  }
}

class ArcadeResultDialog extends ConsumerWidget {
  const ArcadeResultDialog(this.s, this.r, {super.key});
  final ShooterState s;
  final RunResult r;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), won = s.status == SessionStatus.won;
    return DialogPanel(title: t(won ? 'board_cleared' : 'game_over'), mascot: won || r.isNewBest ? 'pip_cheer' : 'pip_happy', children: [
      ScorePlaque(s.score, isBest: r.isNewBest),
      const SizedBox(height: 10),
      StatTable([
        ('ui/dock_event', t('best_score'), '${r.best}'),
        if (s.rules.endlessStages) ('ui/dock_stats', t('stage'), '${s.stage}'),
        ('ui/stat_streak', t('best_streak'), '${s.stats.bestCombo}'),
        ('ui/stat_popped', t('popped'), '${s.stats.popped}'),
        ('ui/stat_dropped', t('dropped'), '${s.stats.dropped}'),
        ('ui/stat_target', t('bubbles_left'), '${s.board.count()}'),
      ]),
      const SizedBox(height: 8),
      CoinPrize(r.coins),
      const SizedBox(height: 8),
      PopupButton(t('play_again'), icon: 'restart', onTap: () => Navigator.of(context).pop(ResultChoice.retry)),
      const SizedBox(height: 6),
      PopupButton(t('home'), icon: 'home', tone: PopupTone.blue, onTap: () => Navigator.of(context).pop(ResultChoice.leave)),
    ]);
  }
}

class WorldCompleteDialog extends ConsumerWidget {
  const WorldCompleteDialog(this.unlocked, {super.key});
  final int unlocked;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), w = ref.watch(contentProvider).worlds[unlocked - 1];
    return DialogPanel(title: t('world_complete'), mascot: 'pip_cheer', children: [
      Center(child: ClipOval(child: SizedBox.square(dimension: 170, child: WorldArt(w.medallion, recolor: w.recolor)))),
      const SizedBox(height: 10),
      Text(t('world_unlocked', {'world': t('world_${w.key}')}), textAlign: TextAlign.center, style: context.strongStyle.copyWith(fontSize: 18)),
      const SizedBox(height: 14),
      PopupButton(t('continue'), icon: 'play', onTap: () => Navigator.of(context).pop()),
    ]);
  }
}

/// Stars land one after another, each with its sound.
class RevealingStars extends ConsumerStatefulWidget {
  const RevealingStars(this.stars, {super.key});
  final int stars;
  @override
  ConsumerState<RevealingStars> createState() => _RevealingStarsState();
}

class _RevealingStarsState extends ConsumerState<RevealingStars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  int _played = 0;
  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (_played < widget.stars && _c.value > .12 + _played * .28) {
        _played++;
        ref.read(audioProvider).play(Sfx.star);
      }
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${widget.stars} / 3',
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => Stack(clipBehavior: Clip.none, children: [
            const Positioned(left: -24, right: -24, top: -16, bottom: -16, child: LightRays(color: Color(0x8CFFD95C))),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: EdgeInsets.fromLTRB(4, 0, 4, i == 1 ? 14 : 0),
                    child: Transform.rotate(
                      angle: (i - 1) * .14,
                      child: Stack(children: [
                        Image.asset(img('ui/popup_star_empty'), width: i == 1 ? 82 : 72, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
                        if (i < widget.stars)
                          Transform.scale(
                            scale: Curves.elasticOut.transform(((_c.value - .1 - i * .28) / .34).clamp(0, 1)),
                            child: Image.asset(img('ui/popup_star'), width: i == 1 ? 82 : 72, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
                          ),
                      ]),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      );
}

class Confetti extends ConsumerStatefulWidget {
  const Confetti({super.key});
  @override
  ConsumerState<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends ConsumerState<Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ref.watch(settingsProvider.select((s) => s.reducedMotion)) ? const SizedBox() : CustomPaint(painter: _ConfettiPainter(_c));
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.a) : super(repaint: a);
  final Animation<double> a;
  @override
  void paint(Canvas canvas, Size size) {
    if (a.value >= 1) return;
    final r = math.Random(5);
    for (var i = 0; i < 70; i++) {
      final x0 = r.nextDouble(), v = .5 + r.nextDouble() * .7, sway = r.nextDouble() * 6, color = Palette.bubble(.values[r.nextInt(8)]);
      final y = (a.value * v * 1.5 - .15) * size.height;
      canvas.save();
      canvas.translate(x0 * size.width + math.sin(a.value * 9 + sway) * 14, y);
      canvas.rotate(a.value * 10 + sway);
      canvas.drawRect(const Rect.fromLTWH(-5, -3, 10, 6), Paint()..color = color.withValues(alpha: (1 - a.value).clamp(0, 1)));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
