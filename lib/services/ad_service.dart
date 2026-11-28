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
  bool _adsRemoved = false;
  bool _isInterstitialAdReady = false;
  bool _isRewardedAdReady = false;

  BannerAd? _bannerAd;
  bool _bannerLoaded = false;
  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;

  bool get isInitialized => _isInitialized;
  bool get adsRemoved => _adsRemoved;
  bool get adsEnabled => _isInitialized && !_adsRemoved;
  bool get isInterstitialAdReady => _isInterstitialAdReady && adsEnabled;
  bool get isRewardedAdReady => _isRewardedAdReady && adsEnabled;
  bool get isBannerReady => _bannerLoaded && _bannerAd != null && adsEnabled;

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _adsRemoved = prefs.getBool(PrefsKeys.removeAds) ?? false;

      if (_adsRemoved) {
        _isInitialized = true;
        if (kDebugMode) {
          print('📱 AdService: ads removed — skipping MobileAds init');
        }
        notifyListeners();
        return;
      }

      await MobileAds.instance.initialize();
      _isInitialized = true;
      if (kDebugMode) {
        print('📱 AdService initialized (AdMob)');
      }
      notifyListeners();

      // Prefetch fullscreen ads; banner is created on demand by AdBanner.
      unawaited(loadInterstitialAd());
      unawaited(loadRewardedAd());
    } catch (e) {
      _isInitialized = false;
      if (kDebugMode) {
        print('❌ AdService init failed (no-op): $e');
      }
      notifyListeners();
    }
  }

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
    if (!adsEnabled) return;

    try {
      await InterstitialAd.load(
        adUnitId: AdConfig.interstitialAdUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitialAd = ad;
            _isInterstitialAdReady = true;
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (ad) {
                ad.dispose();
                _interstitialAd = null;
                _isInterstitialAdReady = false;
                loadInterstitialAd();
              },
              onAdFailedToShowFullScreenContent: (ad, error) {
                ad.dispose();
                _interstitialAd = null;
                _isInterstitialAdReady = false;
                if (kDebugMode) print('❌ Interstitial show failed: $error');
                loadInterstitialAd();
              },
            );
            notifyListeners();
            if (kDebugMode) print('📱 Interstitial loaded');
          },
          onAdFailedToLoad: (error) {
            _interstitialAd = null;
            _isInterstitialAdReady = false;
            if (kDebugMode) print('❌ Interstitial load failed: $error');
            notifyListeners();
          },
        ),
      );
    } catch (e) {
      if (kDebugMode) print('❌ Interstitial exception: $e');
    }
  }

  Future<bool> showInterstitialAd() async {
    if (!adsEnabled || !_isInterstitialAdReady || _interstitialAd == null) {
      return false;
    }
    try {
      await _interstitialAd!.show();
      _isInterstitialAdReady = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (kDebugMode) print('❌ showInterstitialAd: $e');
      return false;
    }
  }

  Future<void> showInterstitialAdAfterDelay(Duration delay) async {
    await Future.delayed(delay);
    await showInterstitialAd();
  }

  Future<void> loadRewardedAd() async {
    if (!adsEnabled) return;

    try {
      await RewardedAd.load(
        adUnitId: AdConfig.rewardedAdUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _rewardedAd = ad;
            _isRewardedAdReady = true;
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (ad) {
                ad.dispose();
                _rewardedAd = null;
                _isRewardedAdReady = false;
                loadRewardedAd();
              },
              onAdFailedToShowFullScreenContent: (ad, error) {
                ad.dispose();
                _rewardedAd = null;
                _isRewardedAdReady = false;
                if (kDebugMode) print('❌ Rewarded show failed: $error');
                loadRewardedAd();
              },
            );
            notifyListeners();
            if (kDebugMode) print('📱 Rewarded loaded');
          },
          onAdFailedToLoad: (error) {
            _rewardedAd = null;
            _isRewardedAdReady = false;
            if (kDebugMode) print('❌ Rewarded load failed: $error');
            notifyListeners();
          },
        ),
      );
    } catch (e) {
      if (kDebugMode) print('❌ Rewarded exception: $e');
    }
  }

  /// Shows a rewarded ad. Returns `true` if the user earned the reward.
  Future<bool> showRewardedAd() async {
    if (!adsEnabled) return false;

    if (!_isRewardedAdReady || _rewardedAd == null) {
      await loadRewardedAd();
      await Future.delayed(const Duration(milliseconds: 500));
      if (!_isRewardedAdReady || _rewardedAd == null) return false;
    }

    final ad = _rewardedAd!;
    final completer = Completer<bool>();
    var earned = false;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        _isRewardedAdReady = false;
        if (!completer.isCompleted) completer.complete(earned);
        loadRewardedAd();
        notifyListeners();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _rewardedAd = null;
        _isRewardedAdReady = false;
        if (!completer.isCompleted) completer.complete(false);
        if (kDebugMode) print('❌ Rewarded show failed: $error');
        loadRewardedAd();
        notifyListeners();
      },
    );

    try {
      _isRewardedAdReady = false;
      await ad.show(
        onUserEarnedReward: (ad, reward) {
          earned = true;
        },
      );
      return completer.future;
    } catch (e) {
      if (kDebugMode) print('❌ showRewardedAd: $e');
      if (!completer.isCompleted) completer.complete(false);
      return false;
    }
  }

  Future<void> _disposeAllAds() async {
    await _bannerAd?.dispose();
    _bannerAd = null;
    _bannerLoaded = false;
    await _interstitialAd?.dispose();
    _interstitialAd = null;
    _isInterstitialAdReady = false;
    await _rewardedAd?.dispose();
    _rewardedAd = null;
    _isRewardedAdReady = false;
  }

  @override
  void dispose() {
    _disposeAllAds();
    super.dispose();
  }
}