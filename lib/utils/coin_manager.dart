import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prefs_keys.dart';

/// Low-level prefs helper. Prefer [CoinService] for UI / gameplay balance.
/// Kept for compatibility; reads/writes the same [PrefsKeys.coins] key.
class CoinManager {
  static final CoinManager _instance = CoinManager._internal();
  factory CoinManager() => _instance;
  CoinManager._internal();

  int _cachedCoins = 0;
  int _cachedTotalEarned = 0;
  int _cachedTotalSpent = 0;
  DateTime? _lastUpdate;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _cachedCoins = prefs.getInt(PrefsKeys.coins) ?? 0;
      _cachedTotalEarned = prefs.getInt(PrefsKeys.totalCoinsEarned) ?? 0;
      _cachedTotalSpent = prefs.getInt(PrefsKeys.totalCoinsSpent) ?? 0;
      final lastUpdateMillis = prefs.getInt(PrefsKeys.lastCoinUpdate);
      _lastUpdate = lastUpdateMillis != null
          ? DateTime.fromMillisecondsSinceEpoch(lastUpdateMillis)
          : null;
    } catch (e) {
      debugPrint('Error initializing CoinManager: $e');
    }
  }

  int get currentCoins => _cachedCoins;
  int get totalEarned => _cachedTotalEarned;
  int get totalSpent => _cachedTotalSpent;
  DateTime? get lastUpdate => _lastUpdate;

  Future<void> addCoins(int amount, {String source = 'gameplay'}) async {
    if (amount <= 0) return;
    _cachedCoins += amount;
    _cachedTotalEarned += amount;
    _lastUpdate = DateTime.now();
    await _saveToPrefs();
  }

  Future<bool> spendCoins(int amount, {String reason = 'purchase'}) async {
    if (amount <= 0 || _cachedCoins < amount) return false;
    _cachedCoins -= amount;
    _cachedTotalSpent += amount;
    _lastUpdate = DateTime.now();
    await _saveToPrefs();
    return true;
  }

  Future<void> resetAll() async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.remove(PrefsKeys.coins),
      prefs.remove(PrefsKeys.totalCoinsEarned),
      prefs.remove(PrefsKeys.totalCoinsSpent),
      prefs.remove(PrefsKeys.lastCoinUpdate),
    ]);
    _cachedCoins = 0;
    _cachedTotalEarned = 0;
    _cachedTotalSpent = 0;
    _lastUpdate = null;
  }

  Future<void> _saveToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setInt(PrefsKeys.coins, _cachedCoins),
      prefs.setInt(PrefsKeys.totalCoinsEarned, _cachedTotalEarned),
      prefs.setInt(PrefsKeys.totalCoinsSpent, _cachedTotalSpent),
      if (_lastUpdate != null)
        prefs.setInt(
          PrefsKeys.lastCoinUpdate,
          _lastUpdate!.millisecondsSinceEpoch,
        ),
    ]);
  }

  bool canAfford(int price) => price >= 0 && _cachedCoins >= price;
}