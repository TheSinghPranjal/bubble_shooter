import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:bubble_shooter/game_engine/models/bubble.dart';
import 'package:bubble_shooter/shared/painters/bubble_painter.dart';
import 'package:bubble_shooter/shared/painters/game_images.dart';
import 'package:bubble_shooter/shared/theme/theme.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _cell = 160;

/// Mean colour over the middle of a ball, 0..255.
List<double> _mean(_Pixels d, int column) {
  final sum = [0.0, 0.0, 0.0];
  var n = 0;
  for (var y = 30; y < _cell - 30; y++) {
    for (var x = 30; x < _cell - 30; x++) {
      if (math.pow(x - _cell / 2, 2) + math.pow(y - _cell / 2, 2) > 2500) continue;
      for (var k = 0; k < 3; k++) {
        sum[k] += d.at(column * _cell + x, y, k);
      }
      n++;
    }
  }
  return [for (final s in sum) s / n];
}

class _Pixels {
  const _Pixels(this.bytes, this.width);
  final List<int> bytes;
  final int width;
  int at(int x, int y, int channel) => bytes[(y * width + x) * 4 + channel];
}

double _hue(List<double> c) => HSVColor.fromColor(Color.fromARGB(255, c[0].round(), c[1].round(), c[2].round())).hue;
double _turn(double a, double b) => math.min((a - b).abs(), 360 - (a - b).abs());

void main() {
  testWidgets('lit bubbles keep their palette hue and stay easy to tell apart', (tester) async {
    await tester.runAsync(() async {
      final images = await GameImages.load();
      expect(images.bubbleShader, isNotNull);
      final bubbles = [
        for (final c in BubbleColor.values) Bubble.normal(c),
        for (final t in ['*', 'r/b', 'S', 'G', 'B', 'Fb', 'Lr']) Bubble.fromToken(t),
      ];
      final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
      canvas.drawColor(const Color(0xFF4A3A70), BlendMode.src);
      for (final (i, b) in bubbles.indexed) {
        BubblePainter.paint(canvas, Offset((i + .5) * _cell, _cell / 2), _cell * .46, b, images);
      }
      final image = recorder.endRecording().toImageSync(_cell * bubbles.length, _cell);
      final d = _Pixels((await image.toByteData())!.buffer.asUint8List(), image.width);
      final out = Platform.environment['SHOTS'];
      if (out != null) File('$out/materials.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());

      final means = [for (final c in BubbleColor.values) _mean(d, c.index)];
      for (final c in BubbleColor.values) {
        final p = Palette.bubble(c), wanted = _hue([p.r * 255, p.g * 255, p.b * 255]);
        expect(_turn(_hue(means[c.index]), wanted), lessThan(12), reason: '${c.name} changed hue: ${means[c.index]}');
        for (final o in BubbleColor.values.skip(c.index + 1)) {
          final a = means[c.index], b = means[o.index];
          expect(math.sqrt([for (var k = 0; k < 3; k++) math.pow(a[k] - b[k], 2)].reduce((x, y) => x + y)), greaterThan(45), reason: '${c.name} and ${o.name} look alike');
        }
      }
    });
  });
}
