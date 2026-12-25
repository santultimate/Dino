import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/ad_config.dart';
import '../utils/prefs_keys.dart';

/// Real AdMob integration with graceful no-op when ads fail or are removed.
class AdService with ChangeNotifier {
  bool _isInitialized = false;
  bool _starting = false;
  bool _adsRemoved = false;
  bool _loadingInterstitial = false;
  bool _loadingRewarded = false;
  int _runsSinceInterstitial = 0;
  DateTime _lastFullScreenAd = DateTime.now();

  BannerAd? _bannerAd;
  bool _bannerLoaded = false;
  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;

  bool get isInitialized => _isInitialized;
  bool get adsRemoved => _adsRemoved;
  bool get adsEnabled => _isInitialized && !_adsRemoved;
  bool get isRewardedAdReady => _rewardedAd != null && adsEnabled;
  bool get isBannerReady => _bannerLoaded && _bannerAd != null && adsEnabled;

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _adsRemoved = prefs.getBool(PrefsKeys.removeAds) ?? false;
      notifyListeners();
      if (_adsRemoved) return;

      // Consent first (required in Europe), then the ads SDK.
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () async {
          await ConsentForm.loadAndShowConsentFormIfRequired((error) {
            if (error != null) debugPrint('Consent form: ${error.message}');
          });
          await _startSdkIfAllowed();
        },
        (error) async {
          debugPrint('Consent update failed: ${error.message}');
          await _startSdkIfAllowed(force: !kReleaseMode);
        },
      );
      // Consent given in an earlier session lets ads start right away.
      await _startSdkIfAllowed();
    } catch (e) {
      debugPrint('AdService init failed: $e');
    }
  }

  Future<void> _startSdkIfAllowed({bool force = false}) async {
    if (_isInitialized || _starting || _adsRemoved) return;
    _starting = true;
    try {
      if (!force && !await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      _isInitialized = true;
      notifyListeners();
      unawaited(loadInterstitialAd());
      unawaited(loadRewardedAd());
    } catch (e) {
      debugPrint('Ads SDK failed: $e');
    } finally {
      _starting = false;
    }
  }

  /// Whether the player must be offered a way to change their consent.
  Future<bool> isPrivacyOptionsRequired() async {
    try {
      return await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  Future<void> showPrivacyOptions() =>
      ConsentForm.showPrivacyOptionsForm((error) {
        if (error != null) debugPrint('Privacy options: ${error.message}');
      });

  Future<void> setAdsRemoved(bool removed) async {
    _adsRemoved = removed;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(PrefsKeys.removeAds, removed);
    } catch (_) {}

    if (removed) {
      await _disposeAllAds();
    } else if (_isInitialized) {
      unawaited(loadInterstitialAd());
      unawaited(loadRewardedAd());
    }
    notifyListeners();
  }

  Future<void> loadBannerAd({AdSize size = AdSize.banner}) async {
    if (!adsEnabled) return;
    await _bannerAd?.dispose();
    _bannerAd = null;
    _bannerLoaded = false;

    final ad = BannerAd(
      adUnitId: AdConfig.bannerAdUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          _bannerLoaded = true;
          if (kDebugMode) print('📱 Banner loaded');
          notifyListeners();
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          _bannerAd = null;
          _bannerLoaded = false;
          if (kDebugMode) print('❌ Banner failed: $error');
          notifyListeners();
        },
      ),
    );
    _bannerAd = ad;
    await ad.load();
  }

  /// Returns a live [AdWidget] when ready, otherwise an empty box (no mock UI).
  Widget createBannerAd({double height = 50}) {
    if (!adsEnabled || !_bannerLoaded || _bannerAd == null) {
      return SizedBox(height: height);
    }
    return SizedBox(
      width: _bannerAd!.size.width.toDouble(),
      height: _bannerAd!.size.height.toDouble(),
      child: AdWidget(ad: _bannerAd!),
    );
  }

  Future<void> loadInterstitialAd() async {
    if (!adsEnabled || _interstitialAd != null || _loadingInterstitial) return;
    _loadingInterstitial = true;
    try {
      await InterstitialAd.load(
        adUnitId: AdConfig.interstitialAdUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _loadingInterstitial = false;
            _interstitialAd = ad;
          },
          onAdFailedToLoad: (error) {
            _loadingInterstitial = false;
            debugPrint('Interstitial: $error');
            _retry(loadInterstitialAd);
          },
        ),
      );
    } catch (e) {
      _loadingInterstitial = false;
      debugPrint('Interstitial: $e');
    }
  }

  void _retry(Future<void> Function() load) =>
      Timer(const Duration(seconds: 60), () => unawaited(load()));

  static const int _runsBetweenInterstitials = 3;
  static const Duration _minInterstitialGap = Duration(seconds: 90);

  /// Called when leaving a finished run: at most one ad every 3 runs and
  /// 90 seconds. Completes once the ad is closed.
  Future<void> showInterstitialBetweenRuns() async {
    _runsSinceInterstitial++;
    final ad = _interstitialAd;
    if (!adsEnabled ||
        ad == null ||
        _runsSinceInterstitial < _runsBetweenInterstitials ||
        DateTime.now().difference(_lastFullScreenAd) < _minInterstitialGap) {
      if (ad == null) unawaited(loadInterstitialAd());
      return;
    }
    _interstitialAd = null;
    _runsSinceInterstitial = 0;
    final closed = Completer<void>();
    void done(Ad ad) {
      ad.dispose();
      _lastFullScreenAd = DateTime.now();
      if (!closed.isCompleted) closed.complete();
      unawaited(loadInterstitialAd());
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: done,
      onAdFailedToShowFullScreenContent: (ad, _) => done(ad),
    );
    try {
      await ad.show();
      await closed.future;
    } catch (e) {
      debugPrint('Interstitial show: $e');
    }
  }

  Future<void> loadRewardedAd() async {
    if (!adsEnabled || _rewardedAd != null || _loadingRewarded) return;
    _loadingRewarded = true;
    try {
      await RewardedAd.load(
        adUnitId: AdConfig.rewardedAdUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _loadingRewarded = false;
            _rewardedAd = ad;
            notifyListeners();
          },
          onAdFailedToLoad: (error) {
            _loadingRewarded = false;
            debugPrint('Rewarded: $error');
            _retry(loadRewardedAd);
          },
        ),
      );
    } catch (e) {
      _loadingRewarded = false;
      debugPrint('Rewarded: $e');
    }
  }

  /// Shows a rewarded ad; completes once it is closed, with `true` if the
  /// player earned the reward.
  Future<bool> showRewardedAd() async {
    final ad = _rewardedAd;
    if (!adsEnabled || ad == null) {
      unawaited(loadRewardedAd());
      return false;
    }
    _rewardedAd = null;
    var earned = false;
    final closed = Completer<bool>();
    void done(Ad ad) {
      ad.dispose();
      _lastFullScreenAd = DateTime.now();
      if (!closed.isCompleted) closed.complete(earned);
      notifyListeners();
      unawaited(loadRewardedAd());
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: done,
      onAdFailedToShowFullScreenContent: (ad, _) => done(ad),
    );
    try {
      await ad.show(onUserEarnedReward: (_, __) => earned = true);
      return await closed.future;
    } catch (e) {
      debugPrint('Rewarded show: $e');
      return false;
    }
  }

  Future<void> _disposeAllAds() async {
    await _bannerAd?.dispose();
    _bannerAd = null;
    _bannerLoaded = false;
    await _interstitialAd?.dispose();
    _interstitialAd = null;
    await _rewardedAd?.dispose();
    _rewardedAd = null;
  }

  @override
  void dispose() {
    _disposeAllAds();
    super.dispose();
  }
}