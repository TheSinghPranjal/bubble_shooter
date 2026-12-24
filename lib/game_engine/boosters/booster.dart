import '../rules/shot_resolver.dart';

enum BoosterType {
  bomb, rainbow, fireball, extraShots;

  /// Boosters that replace the projectile; null means it acts at once.
  Projectile? get projectile => switch (this) {
        bomb => const Projectile.bomb(),
        rainbow => const Projectile.rainbow(),
        fireball => const Projectile.fireball(),
        extraShots => null,
      };
  static const int extraShotCount = 5;
}

/// Progress of the two in-game meters.
class BoosterCharge {
  const BoosterCharge({this.fireball = 0, this.bomb = 0});
  final double fireball, bomb;

  double of(BoosterType t) => switch (t) { BoosterType.fireball => fireball, BoosterType.bomb => bomb, _ => 0 };
  bool ready(BoosterType t) => of(t) >= 1;
  BoosterCharge spend(BoosterType t) =>
      BoosterCharge(fireball: t == BoosterType.fireball ? 0 : fireball, bomb: t == BoosterType.bomb ? 0 : bomb);

  /// Fireball needs [streakNeeded] popping shots in a row; one drop of [dropNeeded] bubbles fills the bomb.
  BoosterCharge afterShot({required bool success, required int dropped, required int streakNeeded, required int dropNeeded}) =>
      BoosterCharge(
        fireball: fireball >= 1 ? 1 : success ? (((fireball * streakNeeded).round() + 1) / streakNeeded).clamp(0, 1).toDouble() : 0,
        bomb: bomb >= 1 || dropped >= dropNeeded ? 1 : 0,
      );
}
