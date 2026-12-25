import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/prefs_keys.dart';
import 'time_attack_badge_service.dart';

class SettingsService with ChangeNotifier {
  static const String _themeModeKey = 'theme_mode';
  
  bool _isDarkMode = false;

  bool get isDarkMode => _isDarkMode;

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _isDarkMode = prefs.getBool(_themeModeKey) ?? false;
    notifyListeners();
  }

  Future<void> toggleThemeMode() async {
    _isDarkMode = !_isDarkMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_themeModeKey, _isDarkMode);
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    _isDarkMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_themeModeKey, _isDarkMode);
    notifyListeners();
  }

  /// Forgets scores, badges and today's challenge. Coins, purchases and
  /// owned items stay: they may have been paid for.
  Future<void> resetScores() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith('top_scores') ||
          const {
            'highScoreInfinite',
            'bestScoreTimeAttack',
            'topScoresTimeAttack',
            'highScoreHardcore',
            PrefsKeys.timeAttackBadges,
          }.contains(key)) {
        await prefs.remove(key);
      }
    }
    TimeAttackBadgeService.instance.forget();
    notifyListeners();
  }
}
