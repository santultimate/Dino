import 'dart:io';

import 'package:flutter/foundation.dart';

/// AdMob unit IDs.
///
/// [useProductionAds] gates filled-in production unit IDs in **release** builds.
/// Android banner, interstitial, and rewarded are wired; iOS units stay on Google
/// **test** IDs until you create them and paste non-empty constants below.
///
/// Debug builds always use Google test **unit** IDs (safe for development).
/// The Android **App ID** in AndroidManifest is production (required by AdMob).
class AdConfig {
  AdConfig._();

  /// When `true`, release builds use filled-in production unit IDs.
  /// Empty production placeholders fall back to Google test unit IDs.
  /// Build with `--dart-define=ADMOB_USE_PROD=false` to try a release build
  /// without touching the real ads.
  static const bool useProductionAds =
      bool.fromEnvironment('ADMOB_USE_PROD', defaultValue: true);

  // ---------------------------------------------------------------------------
  // PRODUCTION — Android App ID + banner + interstitial + rewarded live
  // ---------------------------------------------------------------------------
  /// Android AdMob App ID (also set in AndroidManifest.xml).
  static const String kProductionAndroidAppId =
      'ca-app-pub-7487587531173203~7295054120';

  /// TODO: Create an iOS app in AdMob and paste its App ID (iOS needs its own).
  static const String kProductionIosAppId = '';

  static const String kProductionAndroidBanner =
      'ca-app-pub-7487587531173203/7969721409';

  /// TODO: Create iOS Banner unit in AdMob.
  static const String kProductionIosBanner = '';

  static const String kProductionAndroidInterstitial =
      'ca-app-pub-7487587531173203/6994982866';

  /// TODO: Create iOS Interstitial unit in AdMob, then paste ID here.
  static const String kProductionIosInterstitial = '';

  static const String kProductionAndroidRewarded =
      'ca-app-pub-7487587531173203/2717394720';

  /// TODO: Create iOS Rewarded unit in AdMob, then paste ID here.
  static const String kProductionIosRewarded = '';

  // ---------------------------------------------------------------------------
  // Google sample / test IDs (safe for development & review)
  // ---------------------------------------------------------------------------
  static const String kTestAndroidAppId =
      'ca-app-pub-3940256099942544~3347511713';
  static const String kTestIosAppId = 'ca-app-pub-3940256099942544~1458002511';

  static const String kTestAndroidBanner =
      'ca-app-pub-3940256099942544/6300978111';
  static const String kTestIosBanner = 'ca-app-pub-3940256099942544/2934735716';

  static const String kTestAndroidInterstitial =
      'ca-app-pub-3940256099942544/1033173712';
  static const String kTestIosInterstitial =
      'ca-app-pub-3940256099942544/4411468910';

  static const String kTestAndroidRewarded =
      'ca-app-pub-3940256099942544/5224354917';
  static const String kTestIosRewarded =
      'ca-app-pub-3940256099942544/1712485313';

  /// Production unit IDs only in release when the flag is on.
  static bool get _useProd => useProductionAds && !kDebugMode;

  /// Prefer [production] when prod mode and the ID is filled in; else [test].
  static String _resolve(String production, String test) {
    if (_useProd && production.isNotEmpty) return production;
    return test;
  }

  static String get bannerAdUnitId {
    if (Platform.isAndroid) {
      return _resolve(kProductionAndroidBanner, kTestAndroidBanner);
    }
    if (Platform.isIOS) {
      return _resolve(kProductionIosBanner, kTestIosBanner);
    }
    return kTestAndroidBanner;
  }

  static String get interstitialAdUnitId {
    if (Platform.isAndroid) {
      return _resolve(
        kProductionAndroidInterstitial,
        kTestAndroidInterstitial,
      );
    }
    if (Platform.isIOS) {
      return _resolve(kProductionIosInterstitial, kTestIosInterstitial);
    }
    return kTestAndroidInterstitial;
  }

  static String get rewardedAdUnitId {
    if (Platform.isAndroid) {
      return _resolve(kProductionAndroidRewarded, kTestAndroidRewarded);
    }
    if (Platform.isIOS) {
      return _resolve(kProductionIosRewarded, kTestIosRewarded);
    }
    return kTestAndroidRewarded;
  }

  /// Coins granted for a successful rewarded ad (watch for coins).
  static const int rewardedCoinAmount = 30;
}
