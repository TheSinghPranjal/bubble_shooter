import 'dart:math' as math;
import '../board/bubble_board.dart';
import '../board/grid.dart';

/// The complete path of a shot. The guide, the animation and the rules all read this object.
class Trajectory {
  Trajectory({required this.points, this.hitIndex, this.touched = const []});

  /// Shooter, each wall contact, then the final centre position.
  final List<WorldPosition> points;

  /// Struck bubble cell, or null when the ceiling stopped the shot.
  final int? hitIndex;

  /// Cells crossed by a piercing shot, with the travelled distance at contact.
  final List<({int index, double distance})> touched;

  WorldPosition get end => points.last;
  int get bounces => points.length - 2;
  late final double length = [
    for (var i = 1; i < points.length; i++) points[i].distanceTo(points[i - 1]),
  ].fold(0.0, (a, b) => a + b);

  WorldPosition positionAt(double distance) {
    var left = distance;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i], d = a.distanceTo(b);
      if (left <= d && d > 0) return WorldPosition(a.x + (b.x - a.x) * left / d, a.y + (b.y - a.y) * left / d);
      left -= d;
    }
    return end;
  }
}

/// Analytic swept-circle simulation. Angles are radians from straight up, positive to the right.
abstract final class TrajectorySimulator {
  static const double maxAngle = 82 * math.pi / 180;
  static const double contactDistance = 2 * Grid.radius * .88;
  static const int maxBounces = 12;

  static double clampAngle(double angle) => angle.clamp(-maxAngle, maxAngle);

  /// Aim angle from the shooter towards [target]; null when the target is not above the shooter.
  static double? angleTo(WorldPosition target) {
    final dx = target.x - Grid.shooter.x, dy = Grid.shooter.y - target.y;
    if (dy < .4) return null;
    return clampAngle(math.atan2(dx, dy));
  }

  static Trajectory simulate(BubbleBoard board, double angle, {bool piercing = false}) {
    final a = clampAngle(angle);
    var x = Grid.shooter.x, y = Grid.shooter.y, dx = math.sin(a), travelled = 0.0;
    final dy = -math.cos(a);
    final points = [Grid.shooter];
    final targets = [for (final i in board.occupied) (i, Grid.center(i, board.parity))];
    final touched = <({int index, double distance})>[];
    final seen = <int>{};
    const r2 = contactDistance * contactDistance;

    for (var bounce = 0;; bounce++) {
      final tCeiling = (Grid.radius - y) / dy;
      final tWall = dx > 1e-12
          ? (Grid.width - Grid.radius - x) / dx
          : dx < -1e-12
              ? (Grid.radius - x) / dx
              : double.infinity;
      var t = math.min(tCeiling, tWall);
      int? hit;
      final leg = <({int index, double distance})>[];
      for (final (i, c) in targets) {
        final cx = c.x - x, cy = c.y - y;
        final along = cx * dx + cy * dy;
        if (along <= 0) continue;
        final gap = r2 - (cx * cx + cy * cy - along * along);
        if (gap < 0) continue;
        final contact = math.max(0.0, along - math.sqrt(gap));
        if (piercing) {
          if (contact <= t && seen.add(i)) leg.add((index: i, distance: travelled + contact));
        } else if (contact < t) {
          t = contact;
          hit = i;
        }
      }
      touched.addAll(leg..sort((p, q) => p.distance.compareTo(q.distance)));
      x += dx * t;
      y += dy * t;
      travelled += t;
      points.add(WorldPosition(x, y));
      if (hit != null || tCeiling <= tWall || bounce >= maxBounces) {
        return Trajectory(points: points, hitIndex: hit, touched: touched);
      }
      dx = -dx;
    }
  }
}
