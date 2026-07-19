/// In-app product IDs and catalog metadata.
///
/// Create matching products in Google Play Console / App Store Connect,
/// then replace these placeholder IDs before release.
class IapConfig {
  IapConfig._();

  static const String coins100 = 'dino_coins_100';
  static const String coins500 = 'dino_coins_500';
  static const String coins1000 = 'dino_coins_1000';
  static const String removeAds = 'dino_remove_ads';
  static const String starterPack = 'dino_starter_pack';

  static const Set<String> allProductIds = {
    coins100,
    coins500,
    coins1000,
    removeAds,
    starterPack,
  };

  /// Soft price positioning shown when the store is unavailable (simulator).
  static const Map<String, String> fallbackPriceLabels = {
    coins100: '€0.99',
    coins500: '€2.99',
    coins1000: '€4.99',
    removeAds: '€3.99',
    starterPack: '€1.99',
  };

  static const Map<String, int> coinPackAmounts = {
    coins100: 100,
    coins500: 500,
    coins1000: 1000,
    starterPack: 300,
  };

  /// Starter pack also grants these power-up charges (P1 sink bootstrap).
  static const Map<String, int> starterPackPowerUps = {
    'shield': 2,
    'double_coins': 2,
  };

  /// Offer window length for the starter pack (from first app open).
  static const Duration starterPackDuration = Duration(hours: 48);

  static bool isConsumable(String productId) =>
      productId == coins100 ||
      productId == coins500 ||
      productId == coins1000 ||
      productId == starterPack;

  static bool isNonConsumable(String productId) => productId == removeAds;
}