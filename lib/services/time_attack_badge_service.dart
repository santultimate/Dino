import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/time_attack_badge.dart';
import '../utils/prefs_keys.dart';
import 'analytics_service.dart';

/// Persists Time Attack collector badges across sessions.
class TimeAttackBadgeService {
  TimeAttackBadgeService._();
  static final TimeAttackBadgeService instance = TimeAttackBadgeService._();

  final Set<String> _unlockedIds = {};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  Set<String> get unlockedIds => Set.unmodifiable(_unlockedIds);

  int get unlockedCount => _unlockedIds.length;
  int get totalCount => TimeAttackBadge.values.length;

  /// Forgets the badges in memory (after a reset of the scores).
  void forget() {
    _unlockedIds.clear();
    _loaded = false;
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(PrefsKeys.timeAttackBadges) ?? [];
      _unlockedIds
        ..clear()
        ..addAll(list);
      _loaded = true;
    } catch (e) {
      if (kDebugMode) print('TimeAttackBadgeService load: $e');
      _loaded = true;
    }
  }

  bool isUnlocked(TimeAttackBadge badge) => _unlockedIds.contains(badge.id);

  /// Evaluates milestones and unlocks any new badges. Returns newly unlocked.
  Future<List<TimeAttackBadge>> evaluateAndUnlock({
    required int segmentsCompleted,
    required int extensionsCount,
    required int totalSurvivedSeconds,
  }) async {
    await load();
    final newly = <TimeAttackBadge>[];

    Future<void> tryUnlock(TimeAttackBadge badge, bool condition) async {
      if (!condition || _unlockedIds.contains(badge.id)) return;
      _unlockedIds.add(badge.id);
      newly.add(badge);
      await AnalyticsService.instance.logEvent(
        'badge_unlocked',
        parameters: {'badge': badge.id, 'mode': 'time_attack'},
      );
    }

    await tryUnlock(TimeAttackBadge.firstChrono, segmentsCompleted >= 1);
    await tryUnlock(TimeAttackBadge.firstExtend, extensionsCount >= 1);
    await tryUnlock(TimeAttackBadge.tripleExtend, extensionsCount >= 3);
    await tryUnlock(TimeAttackBadge.twoMinutes, totalSurvivedSeconds >= 120);
    await tryUnlock(TimeAttackBadge.fiveExtends, extensionsCount >= 5);
    await tryUnlock(TimeAttackBadge.threeMinutes, totalSurvivedSeconds >= 180);
    await tryUnlock(TimeAttackBadge.chronoLegend, extensionsCount >= 10);

    if (newly.isNotEmpty) {
      await _persist();
    }
    return newly;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        PrefsKeys.timeAttackBadges,
        _unlockedIds.toList()..sort(),
      );
    } catch (e) {
      if (kDebugMode) print('TimeAttackBadgeService persist: $e');
    }
  }
}
