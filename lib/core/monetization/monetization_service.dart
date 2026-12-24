/// Seam for future ads and purchases. Gameplay never waits on it, and the default does nothing,
/// so no screen offers something that cannot be delivered.
abstract interface class MonetizationService {
  bool get rewardedAdsAvailable;
  bool get storeAvailable;

  /// True only if the player watched to the end and earned the reward.
  Future<bool> showRewardedAd(String placement);

  /// Called between levels only, never during play.
  Future<void> maybeShowInterstitial();
}

class NoMonetization implements MonetizationService {
  const NoMonetization();
  @override
  bool get rewardedAdsAvailable => false;
  @override
  bool get storeAvailable => false;
  @override
  Future<bool> showRewardedAd(String placement) async => false;
  @override
  Future<void> maybeShowInterstitial() async {}
}
