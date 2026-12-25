import 'dart:ui' as ui;
import 'package:flutter/services.dart';

/// Decoded art used inside canvases.
class GameImages {
  GameImages(this._images, {this.bubbleShader, this.causticsShader});
  final Map<String, ui.Image> _images;

  /// Null only where no shaders are loaded; painters then fall back to gradients.
  final ui.FragmentShader? bubbleShader, causticsShader;
  static const _files = [
    'obstacles/obstacle_stone', 'obstacles/obstacle_glass', 'obstacles/obstacle_lock', 'obstacles/obstacle_ice', 'obstacles/obstacle_bomb',
    'boosters/booster_bomb', 'boosters/booster_fireball', 'ui/cannon_barrel', 'ui/cannon_base', 'ui/cannon_stand', 'ui/icon_swap',
    'color_rush/rush_spike', 'color_rush/rush_barrel', 'color_rush/rush_base',
  ];

  static Future<GameImages> load() async {
    final programs = Future.wait([for (final s in ['bubble', 'caustics']) ui.FragmentProgram.fromAsset('shaders/$s.frag')]);
    final images = _loadImages();
    final [bubble, caustics] = await programs;
    return GameImages(await images, bubbleShader: bubble.fragmentShader(), causticsShader: caustics.fragmentShader());
  }

  static Future<Map<String, ui.Image>> _loadImages() async => Map.fromEntries(await Future.wait([
        for (final f in _files)
          rootBundle.load('assets/images/$f.png').then((d) async {
            final codec = await ui.instantiateImageCodec(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
            return MapEntry(f, (await codec.getNextFrame()).image);
          }),
      ]));

  ui.Image operator [](String name) => _images[name]!;
}
