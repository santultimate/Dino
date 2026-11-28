import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/prefs_keys.dart';

/// Single source of truth for the player's coin balance.
class CoinService with ChangeNotifier {
  static const int starterCoins = 60;
  /// Reserved for a future home-screen daily claim (not wired in UI yet).
  static const int dailyRewardAmount = 40;

  int _coins = 0;
  int _totalEarned = 0;
  int _totalSpent = 0;
  DateTime? _lastDailyRewardDate;
  bool _isLoading = true;
  bool _ready = false;

  int get currentCoins => _coins;
  int get totalEarned => _totalEarned;
  int get totalSpent => _totalSpent;
  bool get isLoading => _isLoading;
  bool get isReady => _ready;
  bool get canClaimDaily => _checkDailyRewardEligibility();

  CoinService() {
    _load();
  }

  Future<void> _load() async {
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();

      // Migrate legacy key once.
      final modern = prefs.getInt(PrefsKeys.coins);
      final legacy = prefs.getInt(PrefsKeys.legacyCoins);
      if (modern == null && legacy != null) {
        await prefs.setInt(PrefsKeys.coins, legacy);
        await prefs.remove(PrefsKeys.legacyCoins);
      }

      _coins = prefs.getInt(PrefsKeys.coins) ?? 0;
      _totalEarned = prefs.getInt(PrefsKeys.totalCoinsEarned) ?? 0;
      _totalSpent = prefs.getInt(PrefsKeys.totalCoinsSpent) ?? 0;

      final grantedStarter =
          prefs.getBool(PrefsKeys.hasReceivedStarterCoins) ?? false;
      if (!grantedStarter && _coins == 0 && modern == null && legacy == null) {
        _coins = starterCoins;
        _totalEarned = starterCoins;
        await prefs.setBool(PrefsKeys.hasReceivedStarterCoins, true);
        await _persist(prefs);
      } else if (!grantedStarter) {
        await prefs.setBool(PrefsKeys.hasReceivedStarterCoins, true);
      }

      final lastReward = prefs.getString(PrefsKeys.lastDailyReward);
      _lastDailyRewardDate =
          lastReward != null ? DateTime.tryParse(lastReward) : null;
    } catch (e) {
      if (kDebugMode) print('CoinService load error: $e');
      _coins = 0;
    } finally {
      _isLoading = false;
      _ready = true;
      notifyListeners();
    }
  }

  Future<bool> addCoins(int amount, {String source = 'gameplay'}) async {
    if (amount <= 0) return false;
    _coins += amount;
    _totalEarned += amount;
    notifyListeners();
    if (kDebugMode) {
      debugPrint('💰 +$amount ($source) → $_coins');
    }
    return _save();
  }

  Future<bool> spendCoins(int amount, {String reason = 'purchase'}) async {
    if (amount <= 0 || _coins < amount) return false;
    _coins -= amount;
    _totalSpent += amount;
    notifyListeners();
    if (kDebugMode) {
      debugPrint('💰 -$amount ($reason) → $_coins');
    }
    return _save();
  }

  bool canAfford(int price) => price >= 0 && _coins >= price;

  Future<bool> claimDailyReward() async {
    if (!canClaimDaily) return false;
    _lastDailyRewardDate = DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        PrefsKeys.lastDailyReward,
        _lastDailyRewardDate!.toIso8601String(),
      );
    } catch (_) {}
    return addCoins(dailyRewardAmount, source: 'daily_reward');
  }

  Future<bool> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return _persist(prefs);
    } catch (e) {
      if (kDebugMode) print('CoinService save error: $e');
      return false;
    }
  }

  Future<bool> _persist(SharedPreferences prefs) async {
    await prefs.setInt(PrefsKeys.coins, _coins);
    await prefs.setInt(PrefsKeys.totalCoinsEarned, _totalEarned);
    await prefs.setInt(PrefsKeys.totalCoinsSpent, _totalSpent);
    await prefs.setInt(
      PrefsKeys.lastCoinUpdate,
      DateTime.now().millisecondsSinceEpoch,
    );
    return true;
  }

  bool _checkDailyRewardEligibility() {
    final last = _lastDailyRewardDate;
    if (last == null) return true;
    final now = DateTime.now();
    return now.year != last.year ||
        now.month != last.month ||
        now.day != last.day;
  }

  /// Reload from disk (e.g. after external restore).
  Future<void> reload() => _load();
}