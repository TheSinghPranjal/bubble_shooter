import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import '../../game_engine/models/bubble.dart';
import '../theme/theme.dart';
import 'game_images.dart';

/// Draws bubbles from gradients; no bitmap per colour is needed.
abstract final class BubblePainter {
  static void paint(Canvas canvas, Offset c, double r, Bubble b, GameImages images, {bool marks = false}) {
    switch (b.type) {
      case BubbleType.stone: _image(canvas, c, r, images['obstacles/obstacle_stone']);
      case BubbleType.glass: _image(canvas, c, r, images['obstacles/obstacle_glass']);
      case BubbleType.bomb: _image(canvas, c, r, images['obstacles/obstacle_bomb']);
      case BubbleType.rainbow:
        sphere(canvas, c, r, [for (final x in [BubbleColor.red, BubbleColor.orange, BubbleColor.yellow, BubbleColor.green, BubbleColor.blue, BubbleColor.purple]) Palette.bubble(x)]);
        _star(canvas, c, r * .42, Paint()..color = Palette.white);
      case BubbleType.twoColor:
        sphere(canvas, c, r, [Palette.bubble(b.color!), Palette.bubble(b.secondColor!)]);
        if (marks) {
          mark(canvas, c.translate(-r * .4, 0), r * .6, b.color!);
          mark(canvas, c.translate(r * .4, 0), r * .6, b.secondColor!);
        }
      case BubbleType.normal || BubbleType.locked || BubbleType.frozen:
        sphere(canvas, c, r, [Palette.bubble(b.color!)]);
        if (marks) mark(canvas, c, r, b.color!);
        if (b.type == BubbleType.locked) _image(canvas, c, r, images['obstacles/obstacle_lock']);
        if (b.type == BubbleType.frozen) _image(canvas, c, r * 1.04, images['obstacles/obstacle_ice']);
    }
  }

  static void _image(Canvas canvas, Offset c, double r, ui.Image i) => canvas.drawImageRect(
      i, Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()), Rect.fromCircle(center: c, radius: r), Paint()..filterQuality = FilterQuality.medium);

  /// Glossy ball. Several colours become equal vertical (two) or radial (more) slices.
  static void sphere(Canvas canvas, Offset c, double r, List<Color> colors) {
    final rect = Rect.fromCircle(center: c, radius: r);
    if (colors.length == 1) {
      canvas.drawCircle(c, r, Paint()..color = colors.first);
    } else {
      final sweep = 2 * math.pi / colors.length;
      for (final (i, color) in colors.indexed) {
        canvas.drawArc(rect, math.pi / 2 + i * sweep, sweep + .01, true, Paint()..color = color);
      }
    }
    canvas.drawCircle(c, r, Paint()..shader = ui.Gradient.radial(c.translate(-r * .28, -r * .38), r * 1.45, const [Color(0x80FFFFFF), Color(0x00FFFFFF), Color(0x00180A4A), Color(0x8C180A4A)], const [0, .42, .55, 1]));
    canvas.drawCircle(c, r * .96, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .08
      ..shader = ui.Gradient.linear(c.translate(0, -r), c.translate(0, r), const [Color(0x66FFFFFF), Color(0x00FFFFFF), Color(0x73FFFFFF)], const [0, .5, 1]));
    canvas.save();
    canvas.translate(c.dx - r * .36, c.dy - r * .48);
    canvas.rotate(-.6);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * .62, height: r * .34), Paint()..color = const Color(0xD9FFFFFF));
    canvas.restore();
    canvas.drawCircle(c.translate(r * .42, r * .5), r * .09, Paint()..color = const Color(0x80FFFFFF));
  }

  static void _star(Canvas canvas, Offset c, double r, Paint p) => canvas.drawPath(starPath(c, r), p);
  static Path starPath(Offset c, double r, {int points = 5, double inner = .48}) => Path()
    ..addPolygon([for (var i = 0; i < points * 2; i++) c + Offset(math.sin(i * math.pi / points), -math.cos(i * math.pi / points)) * (i.isEven ? r : r * inner)], true);

  /// Colour-blind mark: a different silhouette for each colour.
  static void mark(Canvas canvas, Offset c, double r, BubbleColor color) {
    final s = r * .46;
    final path = switch (color) {
      BubbleColor.red => Path()
        ..moveTo(c.dx, c.dy + s)
        ..cubicTo(c.dx - s * 1.8, c.dy - s * .2, c.dx - s * .8, c.dy - s * 1.4, c.dx, c.dy - s * .4)
        ..cubicTo(c.dx + s * .8, c.dy - s * 1.4, c.dx + s * 1.8, c.dy - s * .2, c.dx, c.dy + s),
      BubbleColor.blue => Path()
        ..moveTo(c.dx, c.dy - s * 1.15)
        ..cubicTo(c.dx + s * 1.5, c.dy + s * .5, c.dx + s * .6, c.dy + s, c.dx, c.dy + s)
        ..cubicTo(c.dx - s * .6, c.dy + s, c.dx - s * 1.5, c.dy + s * .5, c.dx, c.dy - s * 1.15),
      BubbleColor.green => Path()..addPolygon([c + Offset(0, -s), c + Offset(s, s * .8), c + Offset(-s, s * .8)], true),
      BubbleColor.yellow => starPath(c, s * 1.15),
      BubbleColor.purple => Path()..addPolygon([c + Offset(0, -s * 1.1), c + Offset(s * .8, 0), c + Offset(0, s * 1.1), c + Offset(-s * .8, 0)], true),
      BubbleColor.cyan => Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(Rect.fromCircle(center: c, radius: s))
        ..addOval(Rect.fromCircle(center: c, radius: s * .5)),
      BubbleColor.orange => Path()..addRect(Rect.fromCircle(center: c, radius: s * .78)),
      BubbleColor.pink => Path()
        ..addRect(Rect.fromCenter(center: c, width: s * 2, height: s * .7))
        ..addRect(Rect.fromCenter(center: c, width: s * .7, height: s * 2)),
    };
    canvas.drawPath(path, Paint()..color = const Color(0xF2FFFFFF));
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .08
      ..color = const Color(0xCC2B1B5A));
  }
}

/// Bubbles rasterised once per look and size, then blitted.
class BubbleSprites {
  BubbleSprites(this.images, {required this.marks});
  final GameImages images;
  final bool marks;
  final Map<String, ui.Image> _cache = {};
  int _px = 0;

  void setRadius(double physicalRadius) {
    final px = math.max(8, physicalRadius.ceil());
    if (px == _px) return;
    _px = px;
    dispose();
  }

  void draw(Canvas canvas, Offset c, double r, Bubble b, {double opacity = 1}) {
    if (_px == 0) setRadius(r * 3);
    final image = _cache[b.token] ??= _render(b);
    canvas.drawImageRect(image, Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()), Rect.fromCircle(center: c, radius: r * 1.08),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0, 1)));
  }

  ui.Image _render(Bubble b) {
    final recorder = ui.PictureRecorder();
    final half = _px * 1.08;
    BubblePainter.paint(Canvas(recorder), Offset(half, half), _px.toDouble(), b, images, marks: marks);
    final picture = recorder.endRecording();
    final image = picture.toImageSync((half * 2).ceil(), (half * 2).ceil());
    picture.dispose();
    return image;
  }

  void dispose() {
    for (final i in _cache.values) {
      i.dispose();
    }
    _cache.clear();
  }
}
