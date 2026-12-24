import 'dart:ui' as ui;
import 'package:flutter/services.dart';

/// Decoded art used inside canvases.
class GameImages {
  GameImages(this._images);
  final Map<String, ui.Image> _images;
  static const _files = [
    'obstacles/obstacle_stone', 'obstacles/obstacle_glass', 'obstacles/obstacle_lock', 'obstacles/obstacle_ice', 'obstacles/obstacle_bomb',
    'boosters/booster_bomb', 'boosters/booster_fireball', 'ui/cannon_barrel', 'ui/cannon_base', 'color_rush/rush_spike',
  ];

  static Future<GameImages> load() async => GameImages(Map.fromEntries(await Future.wait([
        for (final f in _files)
          rootBundle.load('assets/images/$f.png').then((d) async {
            final codec = await ui.instantiateImageCodec(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
            return MapEntry(f, (await codec.getNextFrame()).image);
          }),
      ])));

  ui.Image operator [](String name) => _images[name]!;
}
