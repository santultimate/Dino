import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/prefs_keys.dart';

/// Lightweight analytics facade.
///
/// Logs locally (and to debug console). Swap the body of [logEvent] for
/// Firebase Analytics once `google-services.json` / Firebase init is ready.
///
/// TODO(firebase): Wire `FirebaseAnalytics.instance.logEvent` when Firebase
/// is re-enabled in main.dart.
class AnalyticsService {
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();

  bool _initialized = false;
  int _dauDays = 0;

  int get dauDaysTracked => _dauDays;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final todayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      if (prefs.getInt(PrefsKeys.analyticsFirstOpen) == null) {
        await prefs.setInt(
          PrefsKeys.analyticsFirstOpen,
          now.millisecondsSinceEpoch,
        );
        await logEvent('first_open');
      }

      final lastDay = prefs.getString(PrefsKeys.analyticsLastActiveDay);
      _dauDays = prefs.getInt(PrefsKeys.analyticsDauDays) ?? 0;
      if (lastDay != todayKey) {
        _dauDays += 1;
        await prefs.setString(PrefsKeys.analyticsLastActiveDay, todayKey);
        await prefs.setInt(PrefsKeys.analyticsDauDays, _dauDays);
        await logEvent('daily_active', parameters: {'dau_days': _dauDays});
      }

      _initialized = true;
    } catch (e) {
      if (kDebugMode) print('AnalyticsService init: $e');
    }
  }

  Future<void> logEvent(
    String name, {
    Map<String, Object?> parameters = const {},
  }) async {
    if (kDebugMode) {
      debugPrint('📊 analytics:$name $parameters');
    }
    // TODO(firebase):
    // await FirebaseAnalytics.instance.logEvent(name: name, parameters: ...);
  }

  Future<void> logScreen(String screenName) =>
      logEvent('screen_view', parameters: {'screen_name': screenName});

  Future<void> logPurchase({
    required String productId,
    String? price,
  }) =>
      logEvent(
        'iap_purchase',
        parameters: {'product_id': productId, if (price != null) 'price': price},
      );

  Future<void> logAdImpression(String format) =>
      logEvent('ad_impression', parameters: {'format': format});

  Future<void> logRewardedComplete(String placement) =>
      logEvent('rewarded_complete', parameters: {'placement': placement});

  Future<void> logCoinEarn(int amount, String source) => logEvent(
        'coin_earn',
        parameters: {'amount': amount, 'source': source},
      );

  Future<void> logCoinSpend(int amount, String reason) => logEvent(
        'coin_spend',
        parameters: {'amount': amount, 'reason': reason},
      );
}