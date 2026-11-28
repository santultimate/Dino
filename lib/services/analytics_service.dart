import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/prefs_keys.dart';

/// Analytics facade: local prefs + Firebase Analytics when enabled.
class AnalyticsService {
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();

  bool _initialized = false;
  bool _firebaseEnabled = false;
  int _dauDays = 0;

  int get dauDaysTracked => _dauDays;

  Future<void> initialize({bool firebaseEnabled = false}) async {
    if (_initialized) return;
    _firebaseEnabled = firebaseEnabled;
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
        // 'first_open' is reserved (Firebase logs it automatically).
        await logEvent('app_first_launch');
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
    if (!_firebaseEnabled) return;
    try {
      final cleaned = <String, Object>{};
      for (final entry in parameters.entries) {
        final v = entry.value;
        if (v == null) continue;
        if (v is String || v is num || v is bool) {
          cleaned[entry.key] = v;
        } else {
          cleaned[entry.key] = v.toString();
        }
      }
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: cleaned.isEmpty ? null : cleaned,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Analytics Firebase log failed: $e');
    }
  }

  /// 'screen_view' is reserved for logEvent; use the dedicated API.
  Future<void> logScreen(String screenName) async {
    if (kDebugMode) debugPrint('📊 analytics:screen_view $screenName');
    if (!_firebaseEnabled) return;
    try {
      await FirebaseAnalytics.instance.logScreenView(screenName: screenName);
    } catch (e) {
      if (kDebugMode) debugPrint('Analytics Firebase log failed: $e');
    }
  }

  Future<void> logPurchase({
    required String productId,
    String? price,
  }) =>
      logEvent(
        'iap_purchase',
        parameters: {'product_id': productId, if (price != null) 'price': price},
      );

  Future<void> logAdImpression(String format) =>
      // 'ad_impression' is reserved for logEvent.
      logEvent('ad_shown', parameters: {'format': format});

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
