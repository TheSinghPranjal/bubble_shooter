import 'package:bubble_shooter/game_engine/board/bubble_board.dart';
import 'package:bubble_shooter/game_engine/board/grid.dart';
import 'package:bubble_shooter/game_engine/boosters/booster.dart';
import 'package:bubble_shooter/game_engine/models/bubble.dart';
import 'package:bubble_shooter/game_engine/models/level.dart';
import 'package:bubble_shooter/game_engine/physics/trajectory.dart';
import 'package:bubble_shooter/game_engine/rules/mode_rules.dart';
import 'package:bubble_shooter/game_engine/rules/shot_resolver.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_state.dart';
import 'package:bubble_shooter/game_engine/services/bubble_queue.dart';

const red = Projectile.bubble(Bubble.normal(BubbleColor.red));
const blue = Projectile.bubble(Bubble.normal(BubbleColor.blue));

/// Board from sparse cells: {(row, col): token}.
BubbleBoard boardOf(Map<(int, int), String> cells, {int parity = 0}) {
  var b = BubbleBoard.empty(parity: parity);
  var id = 1;
  cells.forEach((p, t) => b = b.place(Grid.index(p.$1, p.$2), Bubble.fromToken(t, id: id++)));
  return b;
}

/// First angle whose shot lands on [cell].
double angleFor(BubbleBoard board, int row, int col) {
  for (var a = -1.43; a <= 1.43; a += .002) {
    if (ShotResolver.resolve(board, red, a)?.landing == Grid.index(row, col)) return a;
  }
  throw StateError('No angle reaches [$row,$col]');
}

ShooterState stateOf(BubbleBoard board, {
  BubbleColor current = BubbleColor.red, BubbleColor next = BubbleColor.blue, int? shots = 20, LevelObjective? objective,
  Set<BoosterType> inventory = const {}, BoosterCharge charge = const BoosterCharge(), int? pressureMisses, int? pressureShots,
}) => ShooterState(
      rules: ModeRules(
          mode: GameMode.campaign, palette: BubbleColor.values.sublist(0, 4), shots: shots, inventoryBoosters: inventory,
          chargedBoosters: const {BoosterType.bomb, BoosterType.fireball}, pressureMisses: pressureMisses, pressureShots: pressureShots),
      board: board, queue: BubbleQueue(current: Bubble.normal(current), next: Bubble.normal(next), rngState: 1),
      initial: BoardCensus.of(board), objective: objective, shotsLeft: shots, charge: charge);

const maxAngle = TrajectorySimulator.maxAngle;
