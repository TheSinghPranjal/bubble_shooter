enum BubbleColor {
  red('r'), blue('b'), green('g'), yellow('y'), purple('p'), cyan('c'), orange('o'), pink('k');

  const BubbleColor(this.code);
  final String code;
  int get bit => 1 << index;

  static BubbleColor fromCode(String code) =>
      values.firstWhere((c) => c.code == code, orElse: () => throw FormatException('Unknown bubble color "$code"'));
}

enum BubbleType { normal, twoColor, rainbow, stone, glass, locked, bomb, frozen }

/// Rule flags for one bubble type. The matching code reads these and never names a type.
class BubbleBehavior {
  const BubbleBehavior({
    this.matches = false,
    this.opensOnHit = false,
    this.detonates = false,
    this.shattersOnAdjacentPop = false,
    this.thawsOnAdjacentPop = false,
    this.clearable = true,
    this.scoreBonus = 0,
  });

  final bool matches, opensOnHit, detonates, shattersOnAdjacentPop, thawsOnAdjacentPop;

  /// Whether the bubble has to go for a board to count as cleared.
  final bool clearable;
  final int scoreBonus;

  static const Map<BubbleType, BubbleBehavior> registry = {
    BubbleType.normal: BubbleBehavior(matches: true),
    BubbleType.twoColor: BubbleBehavior(matches: true, scoreBonus: 10),
    BubbleType.rainbow: BubbleBehavior(matches: true, scoreBonus: 10),
    BubbleType.stone: BubbleBehavior(clearable: false, scoreBonus: 25),
    BubbleType.glass: BubbleBehavior(shattersOnAdjacentPop: true, scoreBonus: 25),
    BubbleType.locked: BubbleBehavior(opensOnHit: true, scoreBonus: 25),
    BubbleType.bomb: BubbleBehavior(detonates: true, scoreBonus: 25),
    BubbleType.frozen: BubbleBehavior(thawsOnAdjacentPop: true, scoreBonus: 25),
  };
}

class Bubble {
  const Bubble(this.type, {this.color, this.secondColor, this.id = 0});
  const Bubble.normal(BubbleColor this.color, {this.id = 0}) : type = BubbleType.normal, secondColor = null;
  static const rainbow = Bubble(BubbleType.rainbow);

  final int id;
  final BubbleType type;
  final BubbleColor? color;
  final BubbleColor? secondColor;

  BubbleBehavior get behavior => BubbleBehavior.registry[type]!;

  /// Colours this bubble can match right now, as a bit mask.
  int get matchMask {
    if (!behavior.matches) return 0;
    return type == BubbleType.rainbow ? 0xFF : colorMask;
  }

  /// Colours the bubble shows, even if it cannot match yet (ice, locks).
  int get colorMask => (color?.bit ?? 0) | (secondColor?.bit ?? 0);

  /// The plain bubble left after ice melts or a lock opens.
  Bubble get released => Bubble.normal(color!, id: id);
  Bubble withId(int id) => Bubble(type, color: color, secondColor: secondColor, id: id);

  String get token => switch (type) {
        BubbleType.normal => color!.code,
        BubbleType.twoColor => '${color!.code}/${secondColor!.code}',
        BubbleType.rainbow => '*',
        BubbleType.stone => 'S',
        BubbleType.glass => 'G',
        BubbleType.bomb => 'B',
        BubbleType.locked => 'L${color!.code}',
        BubbleType.frozen => 'F${color!.code}',
      };

  static Bubble fromToken(String t, {int id = 0}) {
    switch (t) {
      case '*': return Bubble(BubbleType.rainbow, id: id);
      case 'S': return Bubble(BubbleType.stone, id: id);
      case 'G': return Bubble(BubbleType.glass, id: id);
      case 'B': return Bubble(BubbleType.bomb, id: id);
    }
    if (t.length == 1) return Bubble.normal(BubbleColor.fromCode(t), id: id);
    if (t.length == 2 && (t[0] == 'L' || t[0] == 'F')) {
      return Bubble(t[0] == 'L' ? BubbleType.locked : BubbleType.frozen, color: BubbleColor.fromCode(t[1]), id: id);
    }
    if (t.length == 3 && t[1] == '/' && t[0] != t[2]) {
      return Bubble(BubbleType.twoColor, color: BubbleColor.fromCode(t[0]), secondColor: BubbleColor.fromCode(t[2]), id: id);
    }
    throw FormatException('Unknown bubble token "$t"');
  }

  @override
  bool operator ==(Object other) =>
      other is Bubble && other.type == type && other.color == color && other.secondColor == secondColor && other.id == id;
  @override
  int get hashCode => Object.hash(type, color, secondColor, id);
  @override
  String toString() => 'Bubble($token#$id)';
}
