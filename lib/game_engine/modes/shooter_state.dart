import '../board/bubble_board.dart';
import '../boosters/booster.dart';
import '../models/bubble.dart';
import '../models/level.dart';
import '../rules/mode_rules.dart';
import '../rules/objective_evaluator.dart';
import '../services/bubble_queue.dart';

enum SessionStatus { playing, won, outOfShots, overflowed }

class SessionStats {
  const SessionStats({
    this.popped = 0, this.dropped = 0, this.shots = 0, this.bestCombo = 0, this.biggestDrop = 0, this.boostersUsed = 0,
    this.fireballsUsed = 0, this.bombCharges = 0, this.byColor = const [0, 0, 0, 0, 0, 0, 0, 0], this.byType = const [0, 0, 0, 0, 0, 0, 0, 0],
  });
  final int popped, dropped, shots, bestCombo, biggestDrop, boostersUsed, fireballsUsed, bombCharges;

  /// Indexed by colour and by type; popped, dropped, thawed and opened bubbles all count.
  final List<int> byColor, byType;
  int get removed => popped + dropped;

  Map<String, dynamic> toJson() => {
        'popped': popped, 'dropped': dropped, 'shots': shots, 'bestCombo': bestCombo, 'biggestDrop': biggestDrop,
        'boosters': boostersUsed, 'fireballs': fireballsUsed, 'bombCharges': bombCharges, 'byColor': byColor, 'byType': byType,
      };
  factory SessionStats.fromJson(Map<String, dynamic> j) => SessionStats(
        popped: j['popped'] as int, dropped: j['dropped'] as int, shots: j['shots'] as int, bestCombo: j['bestCombo'] as int,
        biggestDrop: j['biggestDrop'] as int, boostersUsed: j['boosters'] as int, fireballsUsed: j['fireballs'] as int,
        bombCharges: j['bombCharges'] as int, byColor: (j['byColor'] as List).cast<int>(), byType: (j['byType'] as List).cast<int>(),
      );
}

/// Immutable snapshot of a shooter game, and the only place its board lives.
class ShooterState {
  const ShooterState({
    required this.rules, required this.board, required this.queue, required this.initial, this.objective, this.levelId,
    this.score = 0, this.combo = 0, this.shotsLeft, this.charge = const BoosterCharge(), this.stats = const SessionStats(),
    this.status = SessionStatus.playing, this.stage = 1, this.pressure = 0,
  });

  final ModeRules rules;
  final BubbleBoard board;
  final BubbleQueue queue;
  final BoardCensus initial;
  final LevelObjective? objective;
  final String? levelId;
  final int score, combo, stage;
  final int? shotsLeft;
  final BoosterCharge charge;
  final SessionStats stats;
  final SessionStatus status;

  /// Shots or misses counted towards the next ceiling row.
  final int pressure;

  int? get pressureLimit => rules.pressureShots ?? rules.pressureMisses;
  ObjectiveProgress? get progress => objective == null ? null : ObjectiveEvaluator.evaluate(objective!, initial, board, stats);

  ShooterState copyWith({
    ModeRules? rules, BubbleBoard? board, BubbleQueue? queue, BoardCensus? initial, int? score, int? combo, int? stage, int? shotsLeft,
    BoosterCharge? charge, SessionStats? stats, SessionStatus? status, int? pressure,
  }) => ShooterState(
        rules: rules ?? this.rules, board: board ?? this.board, queue: queue ?? this.queue, initial: initial ?? this.initial,
        objective: objective, levelId: levelId, score: score ?? this.score, combo: combo ?? this.combo, stage: stage ?? this.stage,
        shotsLeft: shotsLeft ?? this.shotsLeft, charge: charge ?? this.charge, stats: stats ?? this.stats,
        status: status ?? this.status, pressure: pressure ?? this.pressure,
      );

  Map<String, dynamic> toJson() => {
        'rules': rules.toJson(), 'board': board.toRows(), 'parity': board.parity, 'queue': queue.toJson(), 'initial': initial.toJson(),
        'objective': objective?.toJson(), 'levelId': levelId, 'score': score, 'combo': combo, 'stage': stage, 'shotsLeft': shotsLeft,
        'fireball': charge.fireball, 'bomb': charge.bomb, 'stats': stats.toJson(), 'status': status.name, 'pressure': pressure,
      };
  factory ShooterState.fromJson(Map<String, dynamic> j) => ShooterState(
        rules: ModeRules.fromJson(j['rules'] as Map<String, dynamic>),
        board: BubbleBoard.parse((j['board'] as List).cast<String>(), parity: j['parity'] as int),
        queue: BubbleQueue.fromJson(j['queue'] as Map<String, dynamic>), initial: BoardCensus.fromJson(j['initial'] as Map<String, dynamic>),
        objective: j['objective'] == null ? null : LevelObjective.fromJson(j['objective'] as Map<String, dynamic>),
        levelId: j['levelId'] as String?, score: j['score'] as int, combo: j['combo'] as int, stage: j['stage'] as int, shotsLeft: j['shotsLeft'] as int?,
        charge: BoosterCharge(fireball: (j['fireball'] as num).toDouble(), bomb: (j['bomb'] as num).toDouble()),
        stats: SessionStats.fromJson(j['stats'] as Map<String, dynamic>), status: SessionStatus.values.byName(j['status'] as String), pressure: j['pressure'] as int,
      );
}

/// What a board held at the start, for objectives measured against it.
class BoardCensus {
  const BoardCensus({required this.clearable, required this.byColor, required this.byType});
  factory BoardCensus.of(BubbleBoard b) => BoardCensus(
      clearable: b.clearableCount, byColor: b.colorCounts, byType: [for (final t in BubbleType.values) b.count((x) => x.type == t)]);
  final int clearable;
  final List<int> byColor, byType;
  Map<String, dynamic> toJson() => {'clearable': clearable, 'byColor': byColor, 'byType': byType};
  factory BoardCensus.fromJson(Map<String, dynamic> j) =>
      BoardCensus(clearable: j['clearable'] as int, byColor: (j['byColor'] as List).cast<int>(), byType: (j['byType'] as List).cast<int>());
}
