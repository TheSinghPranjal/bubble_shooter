import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import '../../core/audio/audio_service.dart';
import '../../game_engine/board/bubble_board.dart';
import '../../game_engine/board/grid.dart';
import '../../game_engine/boosters/booster.dart';
import '../../game_engine/models/bubble.dart';
import '../../game_engine/modes/shooter_engine.dart';
import '../../game_engine/modes/shooter_state.dart';
import '../../game_engine/physics/trajectory.dart';
import '../../game_engine/rules/shot_resolver.dart';
import '../../shared/theme/theme.dart';
import 'effects.dart';

/// What the player is aiming at right now.
class Aim {
  const Aim(this.angle, this.path, this.landing);
  final double angle;
  final Trajectory path;
  final int? landing;
}

class LayerNotifier extends ChangeNotifier {
  void changed() => notifyListeners();
}

/// Plays back finished [ShotOutcome]s. It holds pictures of the board, never the rules.
class BoardAnimator {
  BoardAnimator(ShooterState initial, this.audio, {required this.reducedMotion, required this.word}) : shown = initial, board = initial.board;

  static const double flightSpeed = 62;
  final AudioService audio;
  bool reducedMotion;

  /// Translates popup words.
  String Function(String key) word;

  /// State behind the HUD; updates at impact rather than at release.
  ShooterState shown;
  BubbleBoard board;
  final boardLayer = LayerNotifier(), actionLayer = LayerNotifier(), hud = LayerNotifier();

  final List<Effect> effects = [];
  Aim? aim;
  BoosterType? armed;
  double cannonAngle = 0, slide = 1, time = 0, shake = 0, reload = 1;
  final math.Random _random = math.Random(3);

  ShotOutcome? _shot;
  VoidCallback? _onSettled;
  double _distance = 0, _settle = 0;
  List<double> _bounces = const [];
  bool _impacted = false;

  bool get isBusy => _shot != null;
  bool get isFlying => _shot != null && !_impacted;
  Projectile? get flying => isFlying ? _shot!.result.projectile : null;
  WorldPosition? get flyingAt => isFlying ? _shot!.result.trajectory.positionAt(_distance) : null;

  /// Queue to draw: already advanced while the shot is in the air.
  ShooterState get queueState => _shot?.after ?? shown;

  void show(ShooterState s) {
    shown = s;
    board = s.board;
    _refreshAll();
  }

  void _refreshAll() {
    boardLayer.changed();
    actionLayer.changed();
    hud.changed();
  }

  void play(ShotOutcome shot, {required VoidCallback onSettled}) {
    _shot = shot;
    _onSettled = onSettled;
    _impacted = false;
    _distance = 0;
    reload = 0;
    aim = null;
    armed = null;
    final points = shot.result.trajectory.points;
    var d = 0.0;
    _bounces = [for (var i = 1; i < points.length - 1; i++) d += points[i].distanceTo(points[i - 1])];
    audio.play(shot.result.projectile.kind == ProjectileKind.fireball ? Sfx.fireball : Sfx.launch);
    hud.changed();
  }

  void update(double dt) {
    time += dt;
    var redraw = aim != null || effects.isNotEmpty || isBusy || reload < 1;
    if (reload < 1) reload = math.min(1, reload + dt * 6);
    if (shake > 0) shake = math.max(0, shake - dt * 2.5);
    for (final e in effects) {
      e.advance(dt);
    }
    effects.removeWhere((e) => e.isDone);
    final shot = _shot;
    if (shot != null) {
      if (!_impacted) {
        _fly(shot, dt);
      } else if (slide < 1) {
        slide = math.min(1, slide + dt * 4);
        boardLayer.changed();
      } else if ((_settle -= dt) <= 0) {
        _finish(shot);
      }
    }
    // Charged boosters pulse on the cannon.
    if (armed != null) redraw = true;
    if (redraw) actionLayer.changed();
  }

  void _fly(ShotOutcome shot, double dt) {
    final before = _distance;
    _distance += flightSpeed * dt;
    for (final b in _bounces) {
      if (b > before && b <= _distance) audio.play(Sfx.bounce);
    }
    final kind = shot.result.projectile.kind;
    if (!reducedMotion && _distance < shot.result.trajectory.length) {
      final p = shot.result.trajectory.positionAt(_distance);
      final color = switch (kind) {
        ProjectileKind.fireball => _random.nextBool() ? Palette.gold : Palette.tangerine,
        ProjectileKind.rainbow => Palette.bubble(BubbleColor.values[_random.nextInt(8)]),
        ProjectileKind.bomb => Palette.grey,
        ProjectileKind.bubble => Palette.bubble(shot.result.projectile.bubble!.color!),
      };
      effects.add(Spark(p.x + _random.nextDouble() - .5, p.y + _random.nextDouble() - .5, color, kind == ProjectileKind.bubble ? .3 : .55));
    }
    if (_distance >= shot.result.trajectory.length) _impact(shot);
  }

  void _impact(ShotOutcome shot) {
    _impacted = true;
    final r = shot.result, parity = shot.before.board.parity;
    board = r.board;
    shown = shot.after;
    WorldPosition at(int i) => Grid.center(i, parity);

    final step = r.removed.isEmpty ? 0.0 : math.min(.035, .4 / r.removed.length);
    for (final x in r.removed) {
      final p = at(x.index);
      effects.add(PopEffect(x.bubble, p.x, p.y, delay: x.order * step, simple: reducedMotion, seed: x.index));
    }
    final popTime = r.removed.length * step;
    for (final g in r.detached) {
      for (final d in g) {
        final p = at(d.index);
        effects.add(FallEffect(d.bubble, p.x, p.y, delay: popTime + _random.nextDouble() * .08, vx: (_random.nextDouble() - .5) * 7, spin: (_random.nextDouble() - .5) * 7, simple: reducedMotion));
      }
    }
    for (final i in r.transformed.keys) {
      final p = at(i);
      effects.add(ShardEffect(p.x, p.y, Palette.white));
    }

    final kind = r.projectile.kind;
    final exploded = r.removed.any((x) => x.reason == RemovalReason.exploded);
    final end = r.landing == null ? r.trajectory.end : at(r.landing!);
    if (kind == ProjectileKind.bomb || exploded) {
      effects.add(BlastEffect(end.x, end.y, kind == ProjectileKind.bomb ? 6 : 4));
      audio
        ..play(Sfx.bomb)
        ..haptic(Haptic.heavy);
      if (!reducedMotion) shake = .6;
    }
    if (r.removed.any((x) => x.reason == RemovalReason.shattered)) audio.play(Sfx.shatter);
    if (r.transformed.isNotEmpty) audio.play(Sfx.unlock);
    if (r.isSuccess) {
      audio.play(r.removed.length > 4 ? Sfx.multiPop : Sfx.pop);
      if (!exploded) audio.haptic(r.removed.length > 5 ? Haptic.medium : Haptic.light);
      final y = math.max(3.0, end.y);
      effects.add(TextEffect('+${shot.score.total}', end.x.clamp(3, Grid.width - 3).toDouble(), y, Palette.white, r.removed.length > 6 ? 2.1 : 1.6, delay: .08));
      if (shot.after.combo >= 3 || (shot.after.combo == 0 && shot.stageCleared)) {
        effects.add(TextEffect('${word('combo')} x${math.max(3, shot.after.combo)}', Grid.width / 2, math.min(24, y + 3.2), Palette.gold, 2, delay: .16));
      }
      if (r.detachedCount >= 10) effects.add(TextEffect(word('avalanche'), Grid.width / 2, 20, Palette.gold, 2.6, delay: .3));
    } else {
      audio.play(Sfx.attach);
    }
    if (r.detachedCount > 0) audio.play(Sfx.fall);
    if (shot.bombReady || shot.fireballReady) audio.play(Sfx.chargeReady);
    _settle = r.isSuccess ? popTime * .5 + .12 : .04;
    _refreshAll();
  }

  void _finish(ShotOutcome shot) {
    if (!identical(board, shot.after.board)) {
      // A new ceiling row or stage slides in before control returns.
      board = shot.after.board;
      if (shot.rowAdded) audio.play(Sfx.danger);
      if (shot.stageCleared) {
        audio.play(Sfx.levelComplete);
        effects.add(TextEffect('${word('stage')} ${shot.after.stage}', Grid.width / 2, 16, Palette.gold, 3.2, life: 1.4));
      }
      if (!reducedMotion) {
        slide = 0;
        boardLayer.changed();
        return;
      }
    }
    _shot = null;
    _refreshAll();
    final done = _onSettled;
    _onSettled = null;
    done?.call();
  }

  void dispose() {
    boardLayer.dispose();
    actionLayer.dispose();
    hud.dispose();
  }
}
