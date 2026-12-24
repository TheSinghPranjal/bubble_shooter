import 'dart:math' as math;
import '../models/bubble.dart';
import '../services/seeded_random.dart';

class ColorRushConfig {
  const ColorRushConfig({
    this.lanes = 5, this.lives = 5, this.startSpeed = 5.5, this.maxSpeed = 14, this.startInterval = .85, this.minInterval = .36,
    this.rampSeconds = 110, this.hazardChance = .12, this.targetChance = .45, this.hitsPerTarget = 6, this.graceSeconds = 1.5, this.lifeCombo = 25,
  });
  final int lanes, lives, hitsPerTarget, lifeCombo;
  final double startSpeed, maxSpeed, startInterval, minInterval, rampSeconds, hazardChance, targetChance, graceSeconds;
}

class FallingItem {
  FallingItem(this.id, this.x, this.y, this.color);
  final int id;
  final double x;
  double y;

  /// Null for a spike.
  final BubbleColor? color;
  bool get isHazard => color == null;
}

enum RushEventType { correct, wrong, hazard, missed, targetChanged, lifeGained, gameOver }

class RushEvent {
  const RushEvent(this.type, {this.x = 0, this.y = 0, this.color, this.points = 0});
  final RushEventType type;
  final double x, y;
  final BubbleColor? color;
  final int points;
}

/// Falling-bubble reaction game. Unrelated to the shooter; driven only by [tick] and [tap].
class ColorRushEngine {
  ColorRushEngine(int seed, {this.config = const ColorRushConfig()}) : _rng = SeededRandom(seed) {
    lives = config.lives;
    target = _rng.pick(palette);
  }

  static const double width = 22, itemRadius = 1.75;

  /// Extra reach around a bubble so taps do not need to be exact.
  static const double tapRadius = 2.5;
  final ColorRushConfig config;
  final SeededRandom _rng;

  /// Bottom line; set from the visible area so every device uses its whole height.
  double dangerY = 30;
  final List<FallingItem> items = [];
  late BubbleColor target;
  late int lives;
  int score = 0, combo = 0, bestCombo = 0, correct = 0, wrong = 0, missed = 0, hazardsHit = 0;
  double elapsed = 0;
  int _nextId = 1, _hits = 0, _lastLane = -1;
  double _spawnIn = .3, _targetAge = 99;

  bool get isOver => lives <= 0;
  double get ramp => (elapsed / config.rampSeconds).clamp(0, 1).toDouble();
  double get speed => config.startSpeed + (config.maxSpeed - config.startSpeed) * ramp;
  int get speedLevel => 1 + (ramp * 9).floor();
  int get multiplier => math.min(5, 1 + combo ~/ 10);
  List<BubbleColor> get palette => BubbleColor.values.sublist(0, math.min(6, 4 + elapsed ~/ 35));

  List<RushEvent> tick(double dt) {
    if (isOver) return const [];
    final events = <RushEvent>[];
    elapsed += dt;
    _targetAge += dt;
    for (final i in items) {
      i.y += speed * dt;
    }
    for (final i in items.where((i) => i.y >= dangerY).toList()) {
      items.remove(i);
      if (i.color == target && _targetAge > config.graceSeconds && !isOver) {
        missed++;
        _hurt(events, RushEvent(RushEventType.missed, x: i.x, y: i.y, color: i.color));
      }
    }
    _spawnIn -= dt;
    if (_spawnIn <= 0 && !isOver) {
      _spawn();
      _spawnIn += config.startInterval + (config.minInterval - config.startInterval) * ramp;
    }
    return events;
  }

  void _spawn() {
    var lane = _rng.nextInt(config.lanes);
    if (lane == _lastLane) lane = (lane + 1 + _rng.nextInt(config.lanes - 1)) % config.lanes;
    _lastLane = lane;
    final laneWidth = width / config.lanes;
    final color = _rng.chance(config.hazardChance)
        ? null
        : _rng.chance(config.targetChance) ? target : _rng.pick([for (final c in palette) if (c != target) c]);
    items.add(FallingItem(_nextId++, laneWidth * (lane + .5), -itemRadius, color));
  }

  /// Taps a point. Empty space does nothing; of several items in reach the nearest is taken.
  List<RushEvent> tap(double x, double y) {
    if (isOver) return const [];
    FallingItem? hit;
    var best = tapRadius * tapRadius;
    for (final i in items) {
      final d = (i.x - x) * (i.x - x) + (i.y - y) * (i.y - y);
      if (d <= best) {
        best = d;
        hit = i;
      }
    }
    if (hit == null) return const [];
    items.remove(hit);
    final events = <RushEvent>[];
    if (hit.isHazard) {
      hazardsHit++;
      _hurt(events, RushEvent(RushEventType.hazard, x: hit.x, y: hit.y));
    } else if (hit.color != target) {
      wrong++;
      _hurt(events, RushEvent(RushEventType.wrong, x: hit.x, y: hit.y, color: hit.color));
    } else {
      correct++;
      combo++;
      bestCombo = math.max(bestCombo, combo);
      final points = 10 * multiplier;
      score += points;
      events.add(RushEvent(RushEventType.correct, x: hit.x, y: hit.y, color: hit.color, points: points));
      if (combo % config.lifeCombo == 0 && lives < config.lives) {
        lives++;
        events.add(const RushEvent(RushEventType.lifeGained));
      }
      if (++_hits >= config.hitsPerTarget) _changeTarget(events);
    }
    return events;
  }

  void _changeTarget(List<RushEvent> events) {
    _hits = 0;
    _targetAge = 0;
    target = _rng.pick([for (final c in palette) if (c != target) c]);
    events.add(RushEvent(RushEventType.targetChanged, color: target));
  }

  void _hurt(List<RushEvent> events, RushEvent cause) {
    lives--;
    combo = 0;
    events.add(cause);
    if (isOver) events.add(const RushEvent(RushEventType.gameOver));
  }
}
