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
    final world = level != null && level.worldId > 0 ? ref.read(contentProvider).worlds[level.worldId - 1] : null;
    final background = world?.background ??
        'assets/images/backgrounds/background_${state.rules.mode == GameMode.arcade ? 'arcade' : 'classic'}.webp';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pause();
      },
      child: Stack(fit: StackFit.expand, children: [
        GameBackground(background, light: .3, recolor: world?.recolor),
        Column(children: [
          ListenableBuilder(listenable: animator.hud, builder: (_, _) => _Hud(animator.shown, level, onPause: _pause)),
          Expanded(
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(children: [
                    const SizedBox(height: 6),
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
          ),
        ]),
      ]),
    );
  }
}

/// Violet bar across the top: level, goal, stars and pause.
class _Hud extends ConsumerWidget {
  const _Hud(this.s, this.level, {required this.onPause});
  final ShooterState s;
  final LevelDefinition? level;
  final VoidCallback onPause;

  static Widget _box(Widget child, {double? width}) => Container(
        width: width, height: 58, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF8A5BE0), width: 1.5),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF43197F), Color(0xFF5A2AA6)]),
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), value = Type.onDark.copyWith(fontSize: 26, height: 1, color: Palette.gold, fontVariations: const [FontVariation('wght', 800)]);
    final (String top, Widget bottom) = switch (s.rules.mode) {
      GameMode.daily => (t('daily'), const GameIcon('calendar', size: 26, color: Palette.gold)),
      GameMode.classic => (t('classic'), Text(t('difficulty_${s.rules.difficulty.name}'), style: value.copyWith(fontSize: 20))),
      GameMode.arcade => (t('stage'), Text('${s.stage}', style: value)),
      _ => (t('level', {'n': ''}).trim(), Text('${level!.levelNumber}', style: value)),
    };
    final targets = level?.starTargets, best = level == null ? ref.watch(saveProvider.select((x) => x.best(s.rules.mode.name))) : 0;
    return Container(
      padding: EdgeInsets.fromLTRB(10, MediaQuery.paddingOf(context).top + 4, 10, 8),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9A68F2), Color(0xFF7A45DC)]),
        border: Border(bottom: BorderSide(color: Color(0xFFD9C2FF), width: 3)),
        boxShadow: [BoxShadow(color: Color(0x660A1E5A), offset: Offset(0, 4), blurRadius: 8)],
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Row(children: [
            Semantics(
              label: s.rules.mode == GameMode.campaign ? t('level', {'n': level!.levelNumber}) : null,
              child: _box(width: 72, Column(mainAxisSize: MainAxisSize.min, children: [Text(top, style: Type.onDark.copyWith(height: 1.1)), bottom])),
            ),
            if (s.objective != null || s.pressureLimit != null) ...[
              const SizedBox(width: 7),
              _box(
                width: s.objective != null ? 76 : 92,
                s.objective != null
                    ? ObjectiveBadge(s.objective!, s.progress!)
                    : SizedBox(width: 84, child: Text(t('row_in', {'n': s.pressureLimit! - s.pressure}), textAlign: TextAlign.center, style: Type.onDark.copyWith(height: 1.15))),
              ),
            ],
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (targets != null)
                  _StarBar(s.score, targets, won: s.status == SessionStatus.won)
                else
                  GameProgressBar(best == 0 ? (s.score > 0 ? 1 : 0) : s.score / best, color: const Color(0xFF2FC46A), height: 16),
                const SizedBox(height: 2),
                Semantics(label: '${t('score')} ${s.score}', excludeSemantics: true, child: Text('${s.score}', style: Type.onDark.copyWith(fontSize: 18, height: 1.1))),
              ]),
            ),
            const SizedBox(width: 10),
            GameIconButton('pause', round: true, label: t('pause'), color: const Color(0xFF1F6BFF), onTap: onPause),
          ]),
        ),
      ),
    );
  }
}

/// Score towards each star, with the stars above the bar. A star fills and glows once its score is reached.
class _StarBar extends StatelessWidget {
  const _StarBar(this.score, this.targets, {required this.won});
  final int score;
  final StarTargets targets;

  /// A finished level always has its first star, as on the result screen.
  final bool won;

  /// Light grey, for stars still to be earned.
  static const _unlit = ColorFilter.matrix([.2, .5, .1, 0, 50, .2, .5, .1, 0, 48, .2, .5, .1, 0, 60, 0, 0, 0, 1, 0]);
  @override
  Widget build(BuildContext context) {
    final full = targets.threeStars * 1.12, star = Image.asset(img('ui/star_full'), excludeFromSemantics: true);
    // Finishing the level earns the first star, whatever the score; without a target it marks the halfway point to the second.
    final goals = [targets.oneStar > 0 ? targets.oneStar.toDouble() : targets.twoStars / 2, targets.twoStars.toDouble(), targets.threeStars.toDouble()];
    bool lit(double g) => score >= g || (won && g == goals.first);
    return SizedBox(
      height: 34,
      child: LayoutBuilder(
        builder: (_, c) => Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 0, right: 0, bottom: 0, child: GameProgressBar(score / full, color: const Color(0xFF2FC46A), height: 16)),
          for (final g in goals)
            Positioned(
              left: c.maxWidth * g / full - 12, top: 0, width: 24, height: 24,
              child: AnimatedScale(
                scale: lit(g) ? 1.2 : 1, duration: const Duration(milliseconds: 300), curve: Curves.easeOutBack,
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [if (lit(g)) const BoxShadow(color: Color(0xCCFFE14D), blurRadius: 10)]),
                  child: lit(g) ? star : ColorFiltered(colorFilter: _unlit, child: star),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Shots left on a wooden disc beside the cannon, in board coordinates.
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
          left: v.offset.dx + 1.7 * v.scale, top: v.offset.dy + 27 * v.scale, width: 5.4 * v.scale, height: 5.4 * v.scale,
          child: IgnorePointer(
            child: Semantics(
              label: '${t('shots')}: ${s.shotsLeft}', excludeSemantics: true,
              child: Stack(fit: StackFit.expand, children: [
                Image.asset(img('ui/shots_disc'), excludeFromSemantics: true, filterQuality: FilterQuality.medium),
                Padding(
                  padding: EdgeInsets.all(1.05 * v.scale),
                  child: FittedBox(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(t('shots'), style: Type.onDark.copyWith(fontSize: 15, height: 1.1)),
                      Text('${s.shotsLeft}', style: Type.display.copyWith(fontSize: 30, height: 1, color: low ? const Color(0xFFFF8A8A) : Palette.gold)),
                    ]),
                  ),
                ),
              ]),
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
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
      child: LayoutBuilder(builder: (_, c) => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (final b in visible)
          BoosterButton(
            type: b, width: (c.maxWidth / 4 - 14).clamp(60, 92), count: rules.inventoryBoosters.contains(b) ? owned[b] ?? 0 : null,
            allowed: rules.inventoryBoosters.contains(b) || rules.chargedBoosters.contains(b),
            charge: rules.chargedBoosters.contains(b) ? state.charge.of(b) : null, active: armed == b,
            onTap: ShooterEngine.canUse(state, b, owned[b] ?? 0) ? () => onTap(b) : null,
          ),
      ])),
    );
  }
}

/// States: locked by the level, unavailable, ready, active; plus a charge ring.
class BoosterButton extends ConsumerWidget {
  const BoosterButton({super.key, required this.type, required this.onTap, this.count, this.charge, this.allowed = true, this.active = false, this.size = 60, this.width});
  final BoosterType type;
  final VoidCallback? onTap;
  final int? count;
  final double? charge;
  final bool allowed, active;
  final double size;

  /// Defaults to [size].
  final double? width;
  static const _grey = ColorFilter.matrix([.3, .5, .1, 0, 0, .3, .5, .1, 0, 0, .3, .5, .1, 0, 0, 0, 0, 0, .75, 0]);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(contentProvider).boosters[type]!, t = ref.watch(stringsProvider);
    Widget art = Image.asset(info.image, excludeFromSemantics: true);
    // Locked tiles keep their colour: the badge says enough.
    if (onTap == null && allowed) art = ColorFiltered(colorFilter: _grey, child: art);
    return Pressable(
      onTap: onTap, label: '${t('booster_${type.name}')}${count == null ? '' : ' $count'}',
      builder: (_, down) => AnimatedScale(
        scale: down ? .92 : active ? 1.08 : 1, duration: const Duration(milliseconds: 90),
        child: SizedBox(
          width: width ?? size, height: size,
          child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
            ChargeRing(
              charge ?? 0, radius: size * .32,
              child: Container(
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(size * .32),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: active ? const [Color(0xFFFFE97A), Color(0xFFFFB01F)] : const [Color(0xFFB08CFA), Color(0xFF7440D6)]),
                    border: Border.all(color: active ? Palette.white : const Color(0xFFDCCBFF), width: 2.5),
                    boxShadow: [
                      const BoxShadow(color: Color(0x73102A10), offset: Offset(0, 4), blurRadius: 6),
                      if (active || charge == 1) const BoxShadow(color: Palette.gold, blurRadius: 14),
                    ]),
                child: CustomPaint(painter: GlossPainter(size * .32 - 2.5), child: Padding(padding: EdgeInsets.all(size * .07), child: art)),
              ),
            ),
            if (!allowed) Positioned(
                right: -5, bottom: -4,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, border: Border.all(color: const Color(0xFF7D45E6), width: 1.5),
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6A2BD0), Color(0xFF3A108A)])),
                  child: const GameIcon('lock', size: 15),
                ),
              ),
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
          alignment: const Alignment(0, .2),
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
