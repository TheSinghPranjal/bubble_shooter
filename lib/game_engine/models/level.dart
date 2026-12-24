import '../board/bubble_board.dart';
import '../boosters/booster.dart';
import 'bubble.dart';

enum ObjectiveType {
  clearBoard('clear_board'), popCount('pop_count'), collectColor('collect_color'),
  clearSpecial('clear_special'), dropCount('drop_count'), freeObstacles('free_obstacles');

  const ObjectiveType(this.id);
  final String id;
  static ObjectiveType parse(String id) =>
      values.firstWhere((t) => t.id == id, orElse: () => throw FormatException('Unknown objective "$id"'));
}

class LevelObjective {
  const LevelObjective(this.type, {this.target = 0, this.color, this.special});
  final ObjectiveType type;

  /// Ignored by objectives whose target comes from the board.
  final int target;
  final BubbleColor? color;
  final BubbleType? special;

  Map<String, dynamic> toJson() => {
        'type': type.id,
        if (target > 0) 'target': target,
        if (color != null) 'color': color!.name,
        if (special != null) 'special': special!.name,
      };
  factory LevelObjective.fromJson(Map<String, dynamic> j) => LevelObjective(
        ObjectiveType.parse(j['type'] as String),
        target: j['target'] as int? ?? 0,
        color: j['color'] == null ? null : BubbleColor.values.byName(j['color'] as String),
        special: j['special'] == null ? null : BubbleType.values.byName(j['special'] as String),
      );
}

class StarTargets {
  const StarTargets({required this.twoStars, required this.threeStars, this.oneStar = 0, this.minShotsLeft = 0});
  final int oneStar, twoStars, threeStars, minShotsLeft;
  Map<String, dynamic> toJson() =>
      {'oneStar': oneStar, 'twoStars': twoStars, 'threeStars': threeStars, if (minShotsLeft > 0) 'minShotsLeft': minShotsLeft};
  factory StarTargets.fromJson(Map<String, dynamic> j) => StarTargets(
      oneStar: j['oneStar'] as int? ?? 0, twoStars: j['twoStars'] as int, threeStars: j['threeStars'] as int, minShotsLeft: j['minShotsLeft'] as int? ?? 0);
}

class LevelDefinition {
  const LevelDefinition({
    required this.id, required this.worldId, required this.levelNumber, required this.difficulty, required this.shots,
    required this.colors, required this.seed, required this.objective, required this.starTargets, required this.board,
    required this.allowedBoosters, required this.rewardCoins, this.mode = 'campaign',
  });
  final String id, difficulty, mode;
  final int worldId, levelNumber, shots, seed, rewardCoins;
  final List<BubbleColor> colors;
  final LevelObjective objective;
  final StarTargets starTargets;
  final BubbleBoard board;
  final Set<BoosterType> allowedBoosters;

  Map<String, dynamic> toJson() => {
        'id': id, 'worldId': worldId, 'levelNumber': levelNumber, 'mode': mode, 'difficulty': difficulty, 'shots': shots,
        'colors': [for (final c in colors) c.name], 'seed': seed, 'objective': objective.toJson(),
        'starTargets': starTargets.toJson(), 'board': board.toRows(),
        'allowedBoosters': [for (final b in allowedBoosters) b.name], 'reward': {'coins': rewardCoins},
      };

  factory LevelDefinition.fromJson(Map<String, dynamic> j) => LevelDefinition(
        id: j['id'] as String, worldId: j['worldId'] as int, levelNumber: j['levelNumber'] as int,
        mode: j['mode'] as String, difficulty: j['difficulty'] as String, shots: j['shots'] as int,
        colors: [for (final c in j['colors'] as List) BubbleColor.values.byName(c as String)], seed: j['seed'] as int,
        objective: LevelObjective.fromJson(j['objective'] as Map<String, dynamic>),
        starTargets: StarTargets.fromJson(j['starTargets'] as Map<String, dynamic>),
        board: BubbleBoard.parse((j['board'] as List).cast<String>()),
        allowedBoosters: {for (final b in j['allowedBoosters'] as List) BoosterType.values.byName(b as String)},
        rewardCoins: (j['reward'] as Map)['coins'] as int,
      );
}
