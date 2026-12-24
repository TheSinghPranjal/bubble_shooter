import '../board/bubble_board.dart';
import '../board/grid.dart';
import '../matching/detectors.dart';
import '../models/bubble.dart';
import '../physics/landing_resolver.dart';
import '../physics/trajectory.dart';

enum ProjectileKind { bubble, rainbow, bomb, fireball }

class Projectile {
  const Projectile.bubble(Bubble this.bubble) : kind = ProjectileKind.bubble;
  const Projectile.rainbow() : kind = ProjectileKind.rainbow, bubble = Bubble.rainbow;
  const Projectile.bomb() : kind = ProjectileKind.bomb, bubble = null;
  const Projectile.fireball() : kind = ProjectileKind.fireball, bubble = null;

  final ProjectileKind kind;

  /// What gets placed on the board; null for explosives.
  final Bubble? bubble;
  bool get piercing => kind == ProjectileKind.fireball;
}

enum RemovalReason { matched, exploded, burned, shattered }

class RemovedBubble {
  const RemovedBubble(this.index, this.bubble, this.reason, this.order);
  final int index;
  final Bubble bubble;
  final RemovalReason reason;

  /// Position in the reaction, used to stagger effects.
  final int order;
}

/// Everything one shot did, in terms of the grid as it was when the shot was fired.
class ShotResult {
  const ShotResult({
    required this.projectile,
    required this.trajectory,
    required this.landing,
    required this.removed,
    required this.detached,
    required this.transformed,
    required this.board,
  });

  final Projectile projectile;
  final Trajectory trajectory;
  final int? landing;
  final List<RemovedBubble> removed;

  /// Falling groups after support was lost.
  final List<List<({int index, Bubble bubble})>> detached;

  /// Ice melted and locks opened: index to the bubble as it was before.
  final Map<int, Bubble> transformed;
  final BubbleBoard board;

  int get detachedCount => detached.fold(0, (n, g) => n + g.length);
  bool get isSuccess => removed.isNotEmpty;
}

abstract final class ShotResolver {
  static const int bombBoosterRadius = 2;
  static const int bombBubbleRadius = 1;

  /// Resolves a shot, or returns null when there is nowhere legal to land.
  static ShotResult? resolve(BubbleBoard board, Projectile projectile, double angle, {Trajectory? path}) {
    final trajectory = path ?? TrajectorySimulator.simulate(board, angle, piercing: projectile.piercing);
    final parity = board.parity;
    final cells = board.toCells();
    final removed = <RemovedBubble>[];
    final transformed = <int, Bubble>{};
    final blasts = <({int index, int radius})>[];
    int? landing;

    void remove(int i, RemovalReason reason) {
      final b = cells[i];
      if (b == null) return;
      cells[i] = null;
      removed.add(RemovedBubble(i, b, reason, removed.length));
      if (b.behavior.detonates) blasts.add((index: i, radius: bombBubbleRadius));
    }

    if (projectile.piercing) {
      for (final t in trajectory.touched) {
        remove(t.index, RemovalReason.burned);
      }
    } else {
      landing = LandingResolver.resolve(board, trajectory);
      if (landing == null) return null;
      if (projectile.kind == ProjectileKind.bomb) {
        blasts.add((index: landing, radius: bombBoosterRadius));
      } else {
        cells[landing] = projectile.bubble!.withId(board.nextId);
        final hit = trajectory.hitIndex;
        final struck = hit == null ? null : cells[hit];
        if (struck != null && struck.behavior.opensOnHit) {
          transformed[hit!] = struck;
          cells[hit] = struck.released;
        }
        final matched = ClusterDetector.matchFrom(cells, parity, landing);
        for (final i in matched) {
          remove(i, RemovalReason.matched);
        }
        if (struck != null && struck.behavior.detonates) remove(hit!, RemovalReason.exploded);
        for (final m in matched) {
          for (final n in Grid.neighbours(m, parity)) {
            final b = cells[n];
            if (b == null) continue;
            if (b.behavior.shattersOnAdjacentPop) {
              remove(n, RemovalReason.shattered);
            } else if (b.behavior.detonates) {
              remove(n, RemovalReason.exploded);
            } else if (b.behavior.thawsOnAdjacentPop) {
              transformed[n] = b;
              cells[n] = b.released;
            }
          }
        }
      }
    }
    for (var head = 0; head < blasts.length; head++) {
      for (final i in Grid.within(blasts[head].index, parity, blasts[head].radius)) {
        remove(i, RemovalReason.exploded);
      }
    }
    // Bubbles destroyed after changing are reported as removed only.
    transformed.removeWhere((i, _) => cells[i] == null);

    final detached = [
      for (final g in FloatingBubbleDetector.groups(FloatingBubbleDetector.find(cells, parity), parity))
        [for (final i in g) (index: i, bubble: cells[i]!)],
    ];
    for (final g in detached) {
      for (final d in g) {
        cells[d.index] = null;
      }
    }
    return ShotResult(
      projectile: projectile,
      trajectory: trajectory,
      landing: landing,
      removed: removed,
      detached: detached,
      transformed: transformed,
      board: BubbleBoard.fromCells(cells, parity: parity),
    );
  }
}
