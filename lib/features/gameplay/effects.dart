import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import '../../game_engine/board/grid.dart';
import '../../game_engine/models/bubble.dart';
import '../../shared/painters/bubble_painter.dart';
import '../../shared/theme/theme.dart';

/// A short-lived drawing in world units. One canvas draws them all; none is a widget.
abstract class Effect {
  Effect(this.x, this.y, this.life, {this.delay = 0});
  double x, y;
  final double life, delay;
  double age = 0;
  bool get isDone => age >= delay + life;

  /// 0..1 once started, negative while waiting.
  double get t => (age - delay) / life;
  void advance(double dt) => age += dt;
  void paint(Canvas canvas, BubbleSprites sprites);
}

class PopEffect extends Effect {
  PopEffect(this.bubble, double x, double y, {super.delay, required this.simple, required this.seed}) : super(x, y, .42);
  final Bubble bubble;
  final bool simple;
  final int seed;
  @override
  void paint(Canvas canvas, BubbleSprites sprites) {
    final c = Offset(x, y);
    if (t < .3) {
      final k = math.max(0.0, t) / .3;
      sprites.draw(canvas, c, 1 + .22 * k, bubble);
      canvas.drawCircle(c, 1 + .2 * k, Paint()..color = Color.fromRGBO(255, 255, 255, .55 * k));
      return;
    }
    final k = (t - .3) / .7, fade = (1 - k).clamp(0.0, 1.0);
    final color = bubble.color == null ? Palette.white : Palette.bubble(bubble.color!);
    paintGlow(canvas, c, 1.6 + k * 1.2, color, fade * .6);
    canvas.drawCircle(c, 1.1 + k * .9, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .28 * fade
      ..color = Palette.white.withValues(alpha: fade * .9));
    if (simple) return;
    for (var i = 0; i < 7; i++) {
      final a = i * math.pi * 2 / 7 + seed, d = .8 + k * 1.9;
      canvas.drawCircle(c + Offset(math.cos(a) * d, math.sin(a) * d + k * k * .8), .27 * fade, Paint()..color = i.isEven ? color : Palette.white);
    }
  }
}

class FallEffect extends Effect {
  FallEffect(this.bubble, double x, double y, {super.delay, required this.vx, required this.spin, required this.simple}) : super(x, y, simple ? .3 : 1);
  final Bubble bubble;
  final double vx, spin;
  final bool simple;
  double _vy = -7;
  @override
  void advance(double dt) {
    super.advance(dt);
    if (t < 0 || simple) return;
    _vy += 85 * dt;
    y += _vy * dt;
    x += vx * dt;
    if (x < 1 || x > Grid.width - 1) x = x.clamp(1, Grid.width - 1).toDouble();
  }

  @override
  void paint(Canvas canvas, BubbleSprites sprites) {
    final k = t.clamp(0.0, 1.0), fade = simple ? 1 - k : ((1 - k) * 4).clamp(0.0, 1.0);
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(simple ? 0 : spin * k);
    sprites.draw(canvas, Offset.zero, 1 - .15 * k, bubble, opacity: fade);
    canvas.restore();
  }
}

class BlastEffect extends Effect {
  BlastEffect(double x, double y, this.radius) : super(x, y, .5);
  final double radius;
  @override
  void paint(Canvas canvas, BubbleSprites sprites) {
    final k = Curves.easeOut.transform(t.clamp(0, 1)), fade = 1 - k, c = Offset(x, y);
    paintGlow(canvas, c, radius * (.6 + k), Palette.tangerine, fade * .9);
    canvas.drawCircle(c, radius * k, Paint()..color = Palette.gold.withValues(alpha: fade * .6));
    canvas.drawCircle(c, radius * k * .65, Paint()..color = Palette.white.withValues(alpha: fade * .8));
    canvas.drawCircle(c, radius * k, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .5 * fade + .05
      ..color = Palette.tangerine.withValues(alpha: fade));
  }
}

class ShardEffect extends Effect {
  ShardEffect(double x, double y, this.color) : super(x, y, .5);
  final Color color;
  @override
  void paint(Canvas canvas, BubbleSprites sprites) {
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + .3, d = .7 + t * 2;
      canvas.drawRect(Rect.fromCircle(center: Offset(x + math.cos(a) * d, y + math.sin(a) * d + t * t * 2), radius: .18 * (1 - t)), Paint()..color = color.withValues(alpha: 1 - t));
    }
  }
}

class Spark extends Effect {
  Spark(double x, double y, this.color, this.size) : super(x, y, .32);
  final Color color;
  final double size;
  @override
  void paint(Canvas canvas, BubbleSprites sprites) {
    paintGlow(canvas, Offset(x, y), size * 2.6 * (1 - t), color, (1 - t) * .5);
    canvas.drawCircle(Offset(x, y), size * (1 - t), Paint()..color = color.withValues(alpha: (1 - t) * .8));
  }
}

class TextEffect extends Effect {
  TextEffect(this.text, double x, double y, this.color, this.size, {super.delay, double life = .95}) : super(x, y, life);
  final String text;
  final Color color;
  final double size;
  TextPainter? _outline, _fill;

  TextPainter _layout(Paint? stroke) => TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(text: text, style: TextStyle(fontFamily: 'Baloo2', fontSize: size * 10, height: 1, fontWeight: FontWeight.w700, fontVariations: const [FontVariation('wght', 800)], color: stroke == null ? color : null, foreground: stroke)),
      )..layout();

  @override
  void paint(Canvas canvas, BubbleSprites sprites) {
    if (t < 0) return;
    _outline ??= _layout(Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = size * 2.6
      ..color = Palette.ink);
    _fill ??= _layout(null);
    final appear = Curves.easeOutBack.transform((t * 5).clamp(0, 1));
    canvas.save();
    canvas.translate(x, y - t * 2);
    // Laid out ten times larger, so world-unit text keeps clean metrics. Shrinks away at the end.
    canvas.scale(.1 * appear * ((1 - t) * 5).clamp(0, 1));
    final o = Offset(-_fill!.width / 2, -_fill!.height / 2);
    _outline!.paint(canvas, o);
    _fill!.paint(canvas, o);
    canvas.restore();
  }
}
