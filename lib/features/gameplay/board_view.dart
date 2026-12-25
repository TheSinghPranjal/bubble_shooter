import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import '../../data/models/game_save.dart';
import '../../game_engine/board/grid.dart';
import '../../game_engine/boosters/booster.dart';
import '../../game_engine/models/bubble.dart';
import '../../game_engine/physics/trajectory.dart';
import '../../game_engine/rules/mode_rules.dart';
import '../../game_engine/rules/shot_resolver.dart';
import '../../shared/painters/bubble_painter.dart';
import '../../shared/theme/theme.dart';
import 'board_animator.dart';

/// The one mapping between world units and pixels, for drawing and for input.
class BoardViewport {
  BoardViewport(Size size) : scale = math.min(size.width / Grid.width, size.height / Grid.height) {
    // Spare height goes below the cannon, so the bubbles hang from the top bar.
    offset = Offset((size.width - Grid.width * scale) / 2, (size.height - Grid.height * scale) * .15);
  }
  final double scale;
  late final Offset offset;
  WorldPosition toWorld(Offset p) => WorldPosition((p.dx - offset.dx) / scale, (p.dy - offset.dy) / scale);
  Offset toScreen(WorldPosition p) => Offset(p.x * scale, p.y * scale) + offset;
  void apply(Canvas canvas) {
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);
  }
}

const nextBubblePosition = Offset(17.5, 29.6);

/// Radii of the waiting and the loaded bubble.
const _nextRadius = .92, _loadedRadius = 1.12;

class BoardView extends StatefulWidget {
  const BoardView({super.key, required this.animator, required this.sprites, required this.settings, required this.predict, required this.onShoot, required this.onSwap, required this.label});
  final BoardAnimator animator;
  final BubbleSprites sprites;
  final GameSettings settings;

  /// Path and landing cell for an angle, from the engine.
  final Aim Function(double angle) predict;
  final void Function(Aim aim) onShoot;
  final VoidCallback onSwap;
  final String label;
  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick)..start();
  Duration _last = Duration.zero;
  int? _pointer;
  WorldPosition? _swapFrom;

  BoardAnimator get a => widget.animator;

  @override
  void initState() {
    super.initState();
    _ticker;
  }

  void _tick(Duration now) {
    // A long stall must not make the animation jump.
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    a.update(dt);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _aimAt(WorldPosition p) {
    final angle = TrajectorySimulator.angleTo(p);
    a.aim = angle == null ? null : widget.predict(angle);
    if (angle != null) a.cannonAngle = angle;
    a.actionLayer.changed();
  }

  void _down(PointerDownEvent e, BoardViewport v) {
    if (_pointer != null || a.isBusy) return;
    _pointer = e.pointer;
    final p = v.toWorld(e.localPosition);
    final onQueue = p.distanceTo(Grid.shooter) < 1.8 || p.distanceTo(WorldPosition(nextBubblePosition.dx, nextBubblePosition.dy)) < 2;
    _swapFrom = onQueue ? p : null;
    if (!onQueue) _aimAt(p);
  }

  void _move(PointerMoveEvent e, BoardViewport v) {
    if (e.pointer != _pointer || a.isBusy) return;
    final p = v.toWorld(e.localPosition);
    if (_swapFrom != null && p.distanceTo(_swapFrom!) < 1.2) return;
    _swapFrom = null;
    _aimAt(p);
  }

  void _up(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    final aim = a.aim;
    a.aim = null;
    a.actionLayer.changed();
    if (_swapFrom != null) {
      _swapFrom = null;
      if (!a.isBusy) widget.onSwap();
    } else if (aim != null && !a.isBusy) {
      widget.onShoot(aim);
    }
  }

  void _cancel(PointerCancelEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _swapFrom = null;
    a.aim = null;
    a.actionLayer.changed();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final v = BoardViewport(c.biggest);
        widget.sprites.setRadius(v.scale * MediaQuery.devicePixelRatioOf(context));
        return Semantics(
          label: widget.label,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) => _down(e, v), onPointerMove: (e) => _move(e, v), onPointerUp: _up, onPointerCancel: _cancel,
            child: Stack(fit: StackFit.expand, children: [
              RepaintBoundary(child: CustomPaint(painter: BubbleBoardPainter(a, widget.sprites, v))),
              RepaintBoundary(child: CustomPaint(painter: ActionPainter(a, widget.sprites, v, widget.settings))),
            ]),
          ),
        );
      });
}

/// Resting bubbles, frame and danger line. Repaints only when the shown board changes.
class BubbleBoardPainter extends CustomPainter {
  BubbleBoardPainter(this.a, this.sprites, this.v) : super(repaint: a.boardLayer);
  final BoardAnimator a;
  final BubbleSprites sprites;
  final BoardViewport v;

  @override
  void paint(Canvas canvas, Size size) {
    v.apply(canvas);
    final frame = RRect.fromRectAndRadius(const Rect.fromLTWH(0, -.25, Grid.width, Grid.height), const Radius.circular(.9));
    // Deep sky behind the bubbles, clearing towards the scenery.
    canvas.drawRRect(frame, Paint()..shader = ui.Gradient.linear(frame.outerRect.topCenter, frame.outerRect.bottomCenter, const [Color(0xB3002C78), Color(0x73003A92), Color(0x00104AA0)], const [0, .3, .6]));
    canvas.save();
    canvas.clipRRect(frame);
    final low = a.board.lowestRow >= Grid.dangerRow - 3;
    final danger = Paint()..color = low ? const Color(0xFFFF5D6E) : const Color(0xEBFFFFFF);
    // A dark edge keeps the white dashes readable over snow and clouds.
    final edge = Paint()..color = const Color(0x4D1A2A6B);
    for (var x = .2; x < Grid.width; x += 1.1) {
      canvas.drawRRect(RRect.fromLTRBR(x - .07, Grid.dangerY - .17, x + .77, Grid.dangerY + .17, const Radius.circular(.17)), edge);
      canvas.drawRRect(RRect.fromLTRBR(x, Grid.dangerY - .1, x + .7, Grid.dangerY + .1, const Radius.circular(.1)), danger);
    }
    canvas.translate(0, -(1 - Curves.easeOut.transform(a.slide)) * Grid.rowHeight);
    final parity = a.board.parity, centers = <int, Offset>{};
    for (final i in a.board.occupied) {
      final p = Grid.center(i, parity);
      centers[i] = Offset(p.x, p.y);
    }
    sprites.drawShadows(canvas, [...centers.values], .97);
    centers.forEach((i, c) => sprites.draw(canvas, c, .97, a.board[i]!));
    sprites.drawContacts(canvas, [
      for (final MapEntry(key: i, value: c) in centers.entries)
        for (final n in Grid.neighbours(i, parity))
          if (n > i && centers.containsKey(n)) (c + centers[n]!) / 2,
    ], .97);
    canvas.restore();
    canvas.drawRRect(frame, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .18
      ..shader = ui.Gradient.linear(frame.outerRect.topCenter, frame.outerRect.bottomCenter, const [Color(0xB3BFE4FF), Color(0x4DBFE4FF), Color(0x00BFE4FF)], const [0, .1, .7]));
  }

  @override
  bool shouldRepaint(BubbleBoardPainter old) => old.v.scale != v.scale || old.sprites != sprites || old.a != a;
}

/// Everything that moves: guide, cannon, projectile and effects.
class ActionPainter extends CustomPainter {
  ActionPainter(this.a, this.sprites, this.v, this.settings) : super(repaint: a.actionLayer);
  final BoardAnimator a;
  final BubbleSprites sprites;
  final BoardViewport v;
  final GameSettings settings;

  /// Arcade gives less help: one wall bounce and no landing preview.
  bool get _limited => a.shown.rules.mode == GameMode.arcade;

  @override
  void paint(Canvas canvas, Size size) {
    v.apply(canvas);
    if (a.shake > 0) canvas.translate(math.sin(a.time * 90) * a.shake * .5, math.cos(a.time * 77) * a.shake * .4);
    if (a.aim != null && settings.aimGuide) _guide(canvas, a.aim!);
    _groundShadow(canvas, const Offset(Grid.width / 2, 32.4), 3.4);
    if (_hasNext) _groundShadow(canvas, Offset(nextBubblePosition.dx, nextBubblePosition.dy + 2.7), 2.4);
    _cannon(canvas);
    final p = a.flyingAt;
    if (p != null) {
      final c = Offset(p.x, p.y);
      sprites.drawShadows(canvas, [c], 1);
      paintGlow(canvas, c, 2.1, _glowOf(a.flying!), .55);
      _projectile(canvas, c, 1, a.flying!);
    }
    for (final e in a.effects) {
      e.paint(canvas, sprites);
    }
  }

  bool get _hasNext => a.queueState.shotsLeft == null || a.queueState.shotsLeft! > 1;

  /// Soft contact shadow on the ground under the cannon and the stand.
  static void _groundShadow(Canvas canvas, Offset c, double r) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(1, .2);
    canvas.drawCircle(Offset.zero, r, Paint()..shader = ui.Gradient.radial(Offset.zero, r, const [Color(0x8C0A2A10), Color(0x590A2A10), Color(0x000A2A10)], const [0, .6, 1]));
    canvas.restore();
  }

  static Color _glowOf(Projectile p) => switch (p.kind) {
        ProjectileKind.fireball => Palette.tangerine,
        ProjectileKind.bubble => Palette.bubble(p.bubble!.color ?? BubbleColor.yellow),
        _ => Palette.gold,
      };

  Color get _guideColor => switch (a.armed) {
        BoosterType.fireball => Palette.tangerine,
        BoosterType.bomb => Palette.white,
        BoosterType.rainbow => Palette.gold,
        // The dots show the loaded colour.
        _ => a.queueState.queue.current.color == null || settings.aimStyle != AimStyle.dotted ? const Color(0xD9FFFFFF) : Palette.bubble(a.queueState.queue.current.color!),
      };

  void _guide(Canvas canvas, Aim aim) {
    final maxBounces = _limited ? 1 : 3;
    final all = aim.path.points;
    final complete = aim.path.bounces <= maxBounces;
    final points = [for (final p in all.take(complete ? all.length : maxBounces + 2)) Offset(p.x, p.y)];
    final color = _guideColor;
    if (settings.aimStyle == AimStyle.line) {
      final d = points[1] - points[0];
      final end = points[0] + d / d.distance * math.min(d.distance, 9);
      canvas.drawLine(points[0], end, Paint()
        ..strokeWidth = .3
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(points[0], end, [color, color.withValues(alpha: 0)]));
      return;
    }
    if (settings.aimStyle == AimStyle.laser) {
      final path = Path()..addPolygon(points, false);
      for (final (w, o) in [(.7, .25), (.22, .95)]) {
        canvas.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: o));
      }
    } else {
      var phase = settings.reducedMotion ? 0.0 : (a.time * 3.2) % 1.15;
      final dot = Paint()..color = color, edge = Paint()..color = const Color(0xF2FFFFFF);
      for (var i = 1; i < points.length; i++) {
        final d = points[i] - points[i - 1], length = d.distance;
        var s = phase;
        for (; s < length; s += 1.15) {
          final c = points[i - 1] + d * (s / length);
          // Beads shrink with distance from the cannon, and none show through it.
          final from = (c - points[0]).distance;
          if (from < 4.2) continue;
          final r = ui.lerpDouble(.38, .24, ((from - 4.2) / 14).clamp(0, 1))!;
          canvas.drawCircle(c, r + .1, edge);
          canvas.drawCircle(c, r, dot);
        }
        phase = s - length;
      }
    }
    if (!complete || _limited || aim.landing == null) return;
    final cell = Grid.center(aim.landing!, a.board.parity), c = Offset(cell.x, cell.y);
    final ghost = a.armed == null ? a.queueState.queue.current : a.armed == BoosterType.rainbow ? Bubble.rainbow : null;
    if (ghost != null) sprites.draw(canvas, c, .95, ghost, opacity: .55);
    paintGlow(canvas, c, 1.9, ghost?.color == null ? color : Palette.bubble(ghost!.color!), .4);
    canvas.drawCircle(c, .95, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .14
      ..color = Palette.white);
  }

  /// The vase around its pivot, the middle of the gold ring. 46 art pixels to a world unit.
  static const _barrel = Rect.fromLTWH(-100 / 46, -190 / 46, 200 / 46, 296 / 46);

  void _cannon(Canvas canvas) {
    const s = Offset(Grid.width / 2, 29.4);
    final barrel = sprites.images['ui/cannon_barrel'], base = sprites.images['ui/cannon_base'], stand = sprites.images['ui/cannon_stand'];
    final paint = Paint()..filterQuality = FilterQuality.medium;
    Rect full(ui.Image i) => Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());
    final kick = a.isFlying ? (1 - a.reload) * .5 : 0.0;
    canvas.save();
    canvas.translate(s.dx, s.dy);
    canvas.rotate(a.cannonAngle);
    canvas.drawImageRect(barrel, full(barrel), _barrel.translate(0, kick), paint);
    canvas.restore();
    canvas.drawImageRect(base, full(base), const Rect.fromLTWH(Grid.width / 2 - 2.45, 31.2, 4.9, 1.36), paint);
    if (_hasNext) {
      canvas.drawImageRect(stand, full(stand), Rect.fromCenter(center: nextBubblePosition.translate(0, 1.7), width: 3.8, height: 2.28), paint);
      final swap = sprites.images['ui/icon_swap'];
      if (a.shown.rules.allowSwap) canvas.drawImageRect(swap, full(swap), Rect.fromCenter(center: nextBubblePosition.translate(0, 2.08), width: 1.35, height: 1.35), paint);
    }

    final q = a.queueState, k = Curves.easeOutBack.transform(a.reload);
    final armed = a.armed;
    final loaded = Offset.lerp(nextBubblePosition, s, k)!;
    if (armed != null) {
      final pulse = settings.reducedMotion ? 1.0 : 1 + .06 * math.sin(a.time * 8);
      paintGlow(canvas, s, 2.6 * pulse, _glowOf(armed.projectile!), .8);
      canvas.drawCircle(s, 1.35 * pulse, Paint()..color = Palette.gold.withValues(alpha: .6));
      _projectile(canvas, s, 1.05 * pulse, armed.projectile!);
    } else if (q.shotsLeft != 0) {
      sprites.draw(canvas, loaded, ui.lerpDouble(_nextRadius, _loadedRadius, a.reload)!, q.queue.current);
    }
    if (_hasNext) {
      sprites.draw(canvas, nextBubblePosition, _nextRadius * a.reload.clamp(.01, 1), q.queue.next);
    }
  }

  void _projectile(Canvas canvas, Offset c, double r, Projectile p) {
    final art = switch (p.kind) {
      ProjectileKind.bomb => sprites.images['boosters/booster_bomb'],
      ProjectileKind.fireball => sprites.images['boosters/booster_fireball'],
      _ => null,
    };
    if (art == null) return sprites.draw(canvas, c, r, p.bubble!);
    canvas.drawImageRect(art, Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()), Rect.fromCircle(center: c, radius: r * 1.15), Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(ActionPainter old) => true;
}
