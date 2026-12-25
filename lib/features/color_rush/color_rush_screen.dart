import 'dart:math' as math;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../core/audio/audio_service.dart';
import '../../game_engine/color_rush/color_rush_engine.dart';
import '../../game_engine/models/bubble.dart';
import '../../shared/painters/bubble_painter.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../../shared/widgets/popup.dart';
import '../gameplay/effects.dart';
import '../gameplay/pause_dialog.dart';

class ColorRushScreen extends ConsumerStatefulWidget {
  const ColorRushScreen({super.key});
  @override
  ConsumerState<ColorRushScreen> createState() => _ColorRushScreenState();
}

class _ColorRushScreenState extends ConsumerState<ColorRushScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late ColorRushEngine _engine = _create();
  late final Ticker _ticker = createTicker(_tick)..start();
  late final AudioService _audio = ref.read(audioProvider);
  late BubbleSprites _sprites = BubbleSprites(ref.read(imagesProvider), marks: ref.read(settingsProvider).colorblind);
  final _frame = ValueNotifier(0);
  final List<Effect> _effects = [];
  Duration _last = Duration.zero;
  bool _paused = false;
  double _countdown = 3, _flash = 0;

  ColorRushEngine _create() => ColorRushEngine(ref.read(clockProvider)().microsecondsSinceEpoch & 0x7FFFFFFF);

  @override
  void initState() {
    super.initState();
    _ticker;
    WidgetsBinding.instance.addObserver(this);
    _audio.playMusic(Music.colorRush);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _sprites.dispose();
    _frame.dispose();
    _audio.playMusic(Music.menu);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _pause();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    if (_paused) return;
    for (final e in _effects) {
      e.advance(dt);
    }
    _effects.removeWhere((e) => e.isDone);
    _flash = math.max(0, _flash - dt * 3);
    if (_countdown > 0) {
      _countdown -= dt;
    } else {
      _handle(_engine.tick(dt));
    }
    _frame.value++;
  }

  void _handle(List<RushEvent> events) {
    for (final e in events) {
      switch (e.type) {
        case RushEventType.correct:
          _effects
            ..add(PopEffect(Bubble.normal(e.color!), e.x, e.y, delay: 0, simple: ref.read(settingsProvider).reducedMotion, seed: e.x.round()))
            ..add(TextEffect('+${e.points}', e.x, e.y - 1, Palette.white, 1.5));
          _audio
            ..play(Sfx.pop)
            ..haptic(Haptic.light);
          if (_engine.combo > 0 && _engine.combo % 10 == 0) _effects.add(TextEffect('${ref.read(stringsProvider)('combo')} x${_engine.combo}', 11, 14, Palette.gold, 2.6));
        case RushEventType.wrong || RushEventType.hazard || RushEventType.missed:
          _flash = 1;
          _effects.add(BlastEffect(e.x, e.y, 3));
          _audio
            ..play(Sfx.wrong)
            ..haptic(Haptic.heavy);
        case RushEventType.targetChanged: _audio.play(Sfx.boosterSelect);
        case RushEventType.lifeGained:
          _effects.add(TextEffect('+1', 11, 18, Palette.bubble(BubbleColor.pink), 3));
          _audio.play(Sfx.chargeReady);
        case RushEventType.gameOver: _finish();
      }
    }
  }

  Future<void> _pause() async {
    if (_paused || _engine.isOver) return;
    _paused = true;
    final choice = await showGameDialog<PauseChoice>(context, builder: (_) => const PauseDialog(savesGame: false));
    if (!mounted) return;
    if (choice == PauseChoice.quit) return context.go('/home');
    if (choice == PauseChoice.restart) _reset();
    // A short count-in so play never resumes under the player's finger.
    _countdown = math.max(_countdown, 1.5);
    _paused = false;
  }

  void _reset() {
    _engine = _create();
    _effects.clear();
    _countdown = 3;
  }

  Future<void> _finish() async {
    final result = ref.read(saveProvider.notifier).finishColorRush(_engine), e = _engine, t = ref.read(stringsProvider);
    _audio.play(Sfx.levelFailed);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    _paused = true;
    final again = await showGameDialog<bool>(context, dismissible: false, builder: (c) => DialogPanel(title: t('game_over'), mascot: result.isNewBest ? 'pip_cheer' : 'pip_happy', children: [
          ScorePlaque(e.score, isBest: result.isNewBest),
          const SizedBox(height: 10),
          StatTable([
            ('ui/dock_event', t('best_score'), '${result.best}'),
            ('ui/mode_rush', t('best_combo'), '${e.bestCombo}'),
            ('ui/stat_popped', t('popped'), '${e.correct}'),
            ('ui/stat_target', t('accuracy'), '${e.correct == 0 ? 0 : (100 * e.correct / (e.correct + e.wrong + e.hazardsHit)).round()}%'),
            ('ui/stat_missed', t('missed'), '${e.missed}'),
          ]),
          const SizedBox(height: 8),
          CoinPrize(result.coins),
          const SizedBox(height: 8),
          PopupButton(t('play_again'), icon: 'restart', onTap: () => Navigator.of(c).pop(true)),
          const SizedBox(height: 6),
          PopupButton(t('home'), icon: 'home', tone: PopupTone.blue, onTap: () => Navigator.of(c).pop(false)),
        ]));
    if (!mounted) return;
    if (again != true) return context.go('/home');
    _reset();
    _paused = false;
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(stringsProvider), marks = ref.watch(settingsProvider.select((s) => s.colorblind));
    // The pause dialog can switch the symbols on mid-run.
    if (_sprites.marks != marks) {
      final old = _sprites;
      _sprites = BubbleSprites(ref.read(imagesProvider), marks: marks);
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pause();
      },
      child: Stack(fit: StackFit.expand, children: [
        const GameBackground('assets/images/backgrounds/background_color_rush.webp'),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(children: [
                Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: ValueListenableBuilder(valueListenable: _frame, builder: (_, _, _) => _RushHud(_engine, onPause: _pause))),
                Expanded(
                  child: LayoutBuilder(builder: (_, c) {
                    final scale = c.maxWidth / ColorRushEngine.width, height = c.maxHeight / scale;
                    _engine.dangerY = height - 5.6;
                    _sprites.setRadius(scale * ColorRushEngine.itemRadius * MediaQuery.devicePixelRatioOf(context));
                    return Semantics(
                      label: t('rush'),
                      child: Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (e) {
                          if (!_paused && _countdown <= 0) _handle(_engine.tap(e.localPosition.dx / scale, e.localPosition.dy / scale));
                        },
                        child: RepaintBoundary(child: CustomPaint(key: const ValueKey('rush_board'), size: Size.infinite, painter: _RushPainter(this, _sprites, scale, height))),
                      ),
                    );
                  }),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _RushHud extends ConsumerWidget {
  const _RushHud(this.e, {required this.onPause});
  final ColorRushEngine e;
  final VoidCallback onPause;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider);
    return SizedBox(
      height: 96,
      child: Column(children: [
        SizedBox(
          height: Metrics.topBar,
          child: Row(children: [
            GameIconButton('pause', label: t('pause'), onTap: onPause),
            const SizedBox(width: 10),
            Semantics(label: '${t('lives')}: ${e.lives}', child: Row(children: [
              for (var i = 0; i < e.config.lives; i++) Opacity(opacity: i < e.lives ? 1 : .25, child: Image.asset(img('ui/heart'), width: 26, excludeFromSemantics: true)),
            ])),
            const Spacer(),
            Text('${e.score}', style: Type.display.copyWith(fontSize: 28)),
          ]),
        ),
        Row(children: [
          Pill(child: Row(children: [const GameIcon('motion', size: 20), const SizedBox(width: 6), Text('${t('speed')} ${e.speedLevel}', style: Type.onDark)])),
          const Spacer(),
          if (e.combo > 1) Pill(child: Text('${t('combo')} ${e.combo}  ×${e.multiplier}', style: Type.onDark.copyWith(color: Palette.gold))),
        ]),
      ]),
    );
  }
}

class _RushPainter extends CustomPainter {
  _RushPainter(this._s, this.sprites, this.scale, this.height) : super(repaint: _s._frame);
  final _ColorRushScreenState _s;
  final BubbleSprites sprites;
  final double scale, height;
  @override
  void paint(Canvas canvas, Size size) {
    final e = _s._engine;
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    // Danger zone with warning stripes.
    final y = e.dangerY;
    canvas.drawRect(Rect.fromLTRB(0, y, 22, height), Paint()..color = const Color(0x8022105C));
    final balls = [for (final i in e.items) if (!i.isHazard) (Offset(i.x, i.y), i.color!)];
    // The zone is polished: bubbles meet their mirror image as they come down.
    paintReflection(canvas, y, 22, height - y, () {
      for (final (c, color) in balls) {
        if (c.dy < y + 2 && y - c.dy < height - y + 2) sprites.draw(canvas, c, ColorRushEngine.itemRadius, Bubble.normal(color));
      }
    });
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, y - .3, 22, .6));
    canvas.drawRect(Rect.fromLTWH(0, y - .3, 22, .6), Paint()..color = Palette.gold);
    for (var x = -1.0; x < 23; x += 1.6) {
      canvas.drawPath(Path()..addPolygon([Offset(x, y + .3), Offset(x + .6, y - .3), Offset(x + 1.4, y - .3), Offset(x + .8, y + .3)], true), Paint()..color = Palette.ink);
    }
    canvas.restore();
    final spike = sprites.images['color_rush/rush_spike'], hq = Paint()..filterQuality = FilterQuality.medium;
    const r = ColorRushEngine.itemRadius;
    sprites.drawShadows(canvas, [for (final (c, _) in balls) c], r);
    for (final i in e.items) {
      final c = Offset(i.x, i.y);
      if (i.isHazard) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(e.elapsed * 1.5 + i.id);
        canvas.drawImageRect(spike, Rect.fromLTWH(0, 0, spike.width.toDouble(), spike.height.toDouble()), Rect.fromCircle(center: Offset.zero, radius: r), hq);
        canvas.restore();
      } else {
        sprites.draw(canvas, c, r, Bubble.normal(i.color!));
      }
    }
    // Cannon shows the colour to tap.
    final base = sprites.images['color_rush/rush_base'], barrel = sprites.images['color_rush/rush_barrel'];
    canvas.drawImageRect(barrel, Rect.fromLTWH(0, 0, barrel.width.toDouble(), barrel.height.toDouble()), Rect.fromLTWH(8.8, height - 5.3, 4.4, 5.3), hq);
    canvas.drawImageRect(base, Rect.fromLTWH(0, 0, base.width.toDouble(), base.height.toDouble()), Rect.fromLTWH(7.3, height - 2.6, 7.4, 4), hq);
    paintGlow(canvas, Offset(11, height - 3.4), 3.8, Palette.bubble(e.target), .7);
    canvas.drawCircle(Offset(11, height - 3.4), 2.05, Paint()..color = Palette.white);
    sprites.draw(canvas, Offset(11, height - 3.4), 1.8, Bubble.normal(e.target));
    for (final x in _s._effects) {
      x.paint(canvas, sprites);
    }
    if (_s._flash > 0) canvas.drawRect(Rect.fromLTWH(0, 0, 22, height), Paint()..color = Color.fromRGBO(232, 38, 79, _s._flash * .35));
    if (_s._countdown > 0) {
      final n = _s._countdown.ceil(), k = _s._countdown - n + 1;
      TextEffect('$n', 11, height * .42, Palette.white, 6)
        ..age = .3 + (1 - k) * .1
        ..paint(canvas, sprites);
    }
  }

  @override
  bool shouldRepaint(_RushPainter old) => true;
}
