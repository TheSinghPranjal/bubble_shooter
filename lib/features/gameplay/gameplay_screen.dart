import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../application/shooter_notifier.dart';
import '../../core/audio/audio_service.dart';
import '../../game_engine/boosters/booster.dart';
import '../../game_engine/models/level.dart';
import '../../game_engine/modes/shooter_engine.dart';
import '../../game_engine/modes/shooter_state.dart';
import '../../game_engine/physics/landing_resolver.dart';
import '../../game_engine/rules/mode_rules.dart';
import '../../shared/painters/bubble_painter.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../../shared/widgets/objective_badge.dart';
import 'board_animator.dart';
import 'board_view.dart';
import 'pause_dialog.dart';
import 'result_dialogs.dart';

/// Campaign, daily challenge, Classic and Arcade all play here.
class GameplayScreen extends ConsumerStatefulWidget {
  const GameplayScreen(this.request, {super.key});
  final PlayRequest request;
  @override
  ConsumerState<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends ConsumerState<GameplayScreen> with WidgetsBindingObserver {
  BoardAnimator? _animator;
  late BubbleSprites _sprites = BubbleSprites(ref.read(imagesProvider), marks: ref.read(settingsProvider).colorblind);
  late final AudioService _audio = ref.read(audioProvider);
  bool _dialogOpen = false;
  int _tutorialShots = -1;

  ShooterNotifier get _game => ref.read(shooterProvider.notifier);

  @override
  void initState() {
    super.initState();
    _audio;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start(widget.request));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animator?.dispose();
    _sprites.dispose();
    _audio.playMusic(Music.menu);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _pause();
  }

  void _start(PlayRequest request) {
    if (!mounted) return;
    if (!_game.start(request)) return context.go('/home');
    final s = ref.read(shooterProvider)!, settings = ref.read(settingsProvider);
    final animator = BoardAnimator(s, _audio, reducedMotion: settings.reducedMotion, word: ref.read(stringsProvider).call);
    if (request.arm != null && request.arm!.projectile != null && _game.canUse(request.arm!)) animator.armed = request.arm;
    _audio.playMusic(switch (s.rules.mode) { GameMode.classic => Music.classic, GameMode.arcade => Music.arcade, _ => Music.campaign });
    final old = _animator;
    setState(() {
      _animator = animator;
      _tutorialShots = s.levelId == 'world_01_level_001' && !ref.read(saveProvider).tutorialDone ? 0 : -1;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    // A game closed on its failure screen comes back to it.
    if (s.status != SessionStatus.playing) WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
  }

  Aim _predict(double angle) {
    final s = ref.read(shooterProvider)!;
    final path = ShooterEngine.predict(s, angle, booster: _animator!.armed);
    return Aim(angle, path, path.touched.isEmpty && _animator!.armed != BoosterType.fireball ? LandingResolver.resolve(s.board, path) : null);
  }

  void _shoot(Aim aim) {
    final animator = _animator!, armed = animator.armed;
    final outcome = _game.shoot(aim.angle, booster: armed, path: aim.path);
    if (outcome == null) return;
    animator.play(outcome, onSettled: () {
      if (!mounted) return;
      if (_tutorialShots >= 0) {
        setState(() => _tutorialShots++);
        if (_tutorialShots >= 3) {
          ref.read(saveProvider.notifier).finishTutorial();
          setState(() => _tutorialShots = -1);
        }
      }
      if (outcome.after.status != SessionStatus.playing) Future.delayed(const Duration(milliseconds: 650), _showResult);
    });
  }

  void _swap() {
    if (_animator!.armed != null || !ref.read(shooterProvider)!.rules.allowSwap) return;
    _game.swap();
    _animator!
      ..reload = .3
      ..show(ref.read(shooterProvider)!);
    _audio.play(Sfx.button);
  }

  void _tapBooster(BoosterType b) {
    final animator = _animator!;
    if (animator.isBusy) return;
    if (b == BoosterType.extraShots) {
      if (_game.useExtraShots()) {
        _audio.play(Sfx.chargeReady);
        animator.show(ref.read(shooterProvider)!);
      }
      return;
    }
    if (!_game.canUse(b)) return;
    animator.armed = animator.armed == b ? null : b;
    _audio.play(Sfx.boosterSelect);
    animator.show(animator.shown);
  }

  Future<void> _pause() async {
    final s = ref.read(shooterProvider);
    if (_dialogOpen || _animator == null || s == null || s.status != SessionStatus.playing) return;
    _dialogOpen = true;
    final choice = await showGameDialog<PauseChoice>(context, builder: (_) => const PauseDialog());
    _dialogOpen = false;
    if (!mounted) return;
    _animator!.reducedMotion = ref.read(settingsProvider).reducedMotion;
    if (choice == PauseChoice.restart) {
      ref.read(saveProvider.notifier).closeStoredSession();
      _restart();
    } else if (choice == PauseChoice.quit) {
      _leave();
    }
  }

  void _restart() {
    final s = ref.read(shooterProvider)!;
    _start(s.levelId != null ? PlayRequest.level(s.levelId!) : s.rules.mode == GameMode.classic ? PlayRequest.classic(s.rules.difficulty) : const PlayRequest.arcade());
  }

  void _leave() {
    final id = ref.read(shooterProvider)?.levelId, level = id == null ? null : ref.read(contentProvider).level(id);
    context.go(level == null || level.worldId == 0 ? '/home' : '/worlds/${level.worldId}');
  }

  Future<void> _showResult() async {
    if (!mounted || _dialogOpen) return;
    final s = ref.read(shooterProvider);
    if (s == null || s.status == SessionStatus.playing) return;
    _dialogOpen = true;
    final choice = await showShooterResult(context, ref, s);
    _dialogOpen = false;
    if (!mounted) return;
    switch (choice) {
      case ResultChoice.resume: _animator!.show(ref.read(shooterProvider)!);
      case ResultChoice.next:
        final next = ref.read(contentProvider).next(ref.read(contentProvider).level(s.levelId!)!);
        next == null ? _leave() : _start(PlayRequest.level(next.id));
      case ResultChoice.retry: _restart();
      case ResultChoice.leave || null: _leave();
    }
  }

  @override
  Widget build(BuildContext context) {
    final animator = _animator, state = ref.watch(shooterProvider), t = ref.watch(stringsProvider), settings = ref.watch(settingsProvider);
    if (_sprites.marks != settings.colorblind) {
      final old = _sprites;
      _sprites = BubbleSprites(ref.read(imagesProvider), marks: settings.colorblind);
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    if (animator == null || state == null) return const ColoredBox(color: Palette.ink);
    final level = state.levelId == null ? null : ref.read(contentProvider).level(state.levelId!);
    final background = level != null && level.worldId > 0
        ? ref.read(contentProvider).worlds[level.worldId - 1].background
        : 'assets/images/backgrounds/background_${state.rules.mode == GameMode.arcade ? 'arcade' : 'classic'}.webp';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pause();
      },
      child: Stack(fit: StackFit.expand, children: [
        GameBackground(background),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(children: [
                ListenableBuilder(listenable: animator.hud, builder: (_, _) => _Hud(animator.shown, level, onPause: _pause)),
                Expanded(
                  child: Stack(fit: StackFit.expand, children: [
                    BoardView(animator: animator, sprites: _sprites, settings: settings, predict: _predict, onShoot: _shoot, onSwap: _swap, label: t('board_label')),
                    ListenableBuilder(listenable: animator.hud, builder: (_, _) => _ShotBadge(animator.queueState)),
                    if (_tutorialShots >= 0) TutorialOverlay(step: _tutorialShots),
                  ]),
                ),
                ListenableBuilder(listenable: animator.hud, builder: (_, _) => _BoosterBar(state: animator.shown, armed: animator.armed, busy: animator.isBusy, onTap: _tapBooster)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Hud extends ConsumerWidget {
  const _Hud(this.s, this.level, {required this.onPause});
  final ShooterState s;
  final LevelDefinition? level;
  final VoidCallback onPause;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    final label = switch (s.rules.mode) {
      GameMode.daily => t('daily_challenge'),
      GameMode.classic => '${t('classic')} · ${t('difficulty_${s.rules.difficulty.name}')}',
      GameMode.arcade => '${t('stage')} ${s.stage}',
      _ => t('level', {'n': level!.levelNumber}),
    };
    final targets = level?.starTargets, best = level == null ? ref.watch(saveProvider.select((x) => x.best(s.rules.mode.name))) : 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: Metrics.topBar,
          child: Row(children: [
            GameIconButton('pause', label: t('pause'), onTap: onPause),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                child: Row(children: [
                  Pill(child: Text(label, style: Type.onDark)),
                  const SizedBox(width: 6),
                  if (s.objective != null) ObjectiveBadge(s.objective!, s.progress!),
                  if (s.pressureLimit != null) Pill(child: Text(t('row_in', {'n': s.pressureLimit! - s.pressure}), style: Type.onDark)),
                ]),
              ),
            ),
            const SizedBox(width: 8),
            Semantics(label: '${t('score')} ${s.score}', excludeSemantics: true, child: Text('${s.score}', style: Type.display.copyWith(fontSize: 26))),
          ]),
        ),
        if (targets != null)
          GameProgressBar(s.score / (targets.threeStars * 1.1), color: Palette.gold, height: 12, ticks: [targets.twoStars / (targets.threeStars * 1.1), 1 / 1.1])
        else
          GameProgressBar(best == 0 ? (s.score > 0 ? 1 : 0) : s.score / best, color: Palette.gold, height: 12),
      ]),
    );
  }
}

/// Shots left, beside the cannon in board coordinates.
class _ShotBadge extends ConsumerWidget {
  const _ShotBadge(this.s);
  final ShooterState s;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (s.shotsLeft == null) return const SizedBox();
    final low = s.shotsLeft! <= 5, t = ref.watch(stringsProvider);
    return LayoutBuilder(builder: (_, c) {
      final v = BoardViewport(c.biggest);
      return Stack(children: [
        Positioned(
          left: v.offset.dx + 13.8 * v.scale, top: v.offset.dy + 28.9 * v.scale, width: 5.2 * v.scale, height: 2.8 * v.scale,
          child: IgnorePointer(
            child: FittedBox(
              child: Semantics(
                label: '${t('shots')}: ${s.shotsLeft}', excludeSemantics: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  decoration: BoxDecoration(color: low ? const Color(0xFFE8264F) : Palette.violet, borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.white, width: 2)),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${s.shotsLeft}', style: Type.onDark.copyWith(fontSize: 24, height: 1)),
                    Text(t('shots'), style: Type.label.copyWith(color: Palette.white, height: 1.1)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]);
    });
  }
}

class _BoosterBar extends ConsumerWidget {
  const _BoosterBar({required this.state, required this.armed, required this.busy, required this.onTap});
  final ShooterState state;
  final BoosterType? armed;
  final bool busy;
  final void Function(BoosterType) onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(inventoryProvider), rules = state.rules;
    final visible = [
      for (final b in BoosterType.values)
        if (rules.shots != null || rules.chargedBoosters.contains(b)) b,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (final b in visible)
          BoosterButton(
            type: b, count: rules.inventoryBoosters.contains(b) ? owned[b] ?? 0 : null,
            allowed: rules.inventoryBoosters.contains(b) || rules.chargedBoosters.contains(b),
            charge: rules.chargedBoosters.contains(b) ? state.charge.of(b) : null, active: armed == b,
            onTap: ShooterEngine.canUse(state, b, owned[b] ?? 0) ? () => onTap(b) : null,
          ),
      ]),
    );
  }
}

/// States: locked by the level, unavailable, ready, active; plus a charge ring.
class BoosterButton extends ConsumerWidget {
  const BoosterButton({super.key, required this.type, required this.onTap, this.count, this.charge, this.allowed = true, this.active = false, this.size = 58});
  final BoosterType type;
  final VoidCallback? onTap;
  final int? count;
  final double? charge;
  final bool allowed, active;
  final double size;
  static const _grey = ColorFilter.matrix([.3, .5, .1, 0, 0, .3, .5, .1, 0, 0, .3, .5, .1, 0, 0, 0, 0, 0, .75, 0]);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(contentProvider).boosters[type]!, t = ref.watch(stringsProvider);
    Widget art = Image.asset(info.image, excludeFromSemantics: true);
    if (onTap == null) art = ColorFiltered(colorFilter: _grey, child: art);
    return Pressable(
      onTap: onTap, label: '${t('booster_${type.name}')}${count == null ? '' : ' $count'}',
      builder: (_, down) => AnimatedScale(
        scale: down ? .92 : active ? 1.08 : 1, duration: const Duration(milliseconds: 90),
        child: SizedBox.square(
          dimension: size,
          child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
            ChargeRing(
              charge ?? 0,
              child: Container(
                padding: EdgeInsets.all(size * .14),
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: active ? Palette.gold : const Color(0xCC2B1B5A),
                    border: Border.all(color: active ? Palette.white : const Color(0x80FFFFFF), width: 2.5),
                    boxShadow: [if (active || charge == 1) const BoxShadow(color: Palette.gold, blurRadius: 14)]),
                child: art,
              ),
            ),
            if (!allowed) Positioned(right: -2, bottom: -2, child: Container(padding: const EdgeInsets.all(3), decoration: const BoxDecoration(color: Palette.ink, shape: BoxShape.circle), child: const GameIcon('lock', size: 16))),
            if (allowed && count != null)
              Positioned(
                right: -4, bottom: -2,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 24), padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(color: count == 0 ? Palette.grey : Palette.pink, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.white, width: 2)),
                  child: Text('$count', textAlign: TextAlign.center, style: Type.onDark.copyWith(fontSize: 13)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// First-level hints. Never blocks touches: the player learns by playing.
class TutorialOverlay extends ConsumerWidget {
  const TutorialOverlay({super.key, required this.step});
  final int step;
  @override
  Widget build(BuildContext context, WidgetRef ref) => IgnorePointer(
        child: Align(
          alignment: const Alignment(0, .42),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: GamePanel(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), child: Text(ref.watch(stringsProvider)('tutorial_${step.clamp(0, 2)}'), textAlign: TextAlign.center, style: context.strongStyle)),
            ),
            const SizedBox(height: 8),
            if (step == 0) Bobbing(distance: 22, child: Image.asset(img('ui/tutorial_hand'), width: 56, excludeFromSemantics: true)),
          ]),
        ),
      );
}
