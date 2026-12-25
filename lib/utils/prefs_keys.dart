/// Single registry of SharedPreferences keys used by monetization & economy.
class PrefsKeys {
  PrefsKeys._();

  // Economy
  static const String coins = 'user_coins';
  static const String legacyCoins = 'coins';
  static const String totalCoinsEarned = 'total_coins_earned';
  static const String totalCoinsSpent = 'total_coins_spent';
  static const String lastCoinUpdate = 'last_coin_update';
  static const String hasReceivedStarterCoins = 'has_received_starter_coins';
  static const String lastDailyReward = 'last_daily_reward';

  // Shop / cosmetics
  static const String ownedItems = 'owned_items';
  static const String selectedItem = 'selected_item';
  static const String selectedBackground = 'selected_background';

  // IAP
  static const String removeAds = 'iap_remove_ads';
  static const String starterPackPurchased = 'iap_starter_pack_purchased';
  static const String starterPackFirstSeen = 'starter_pack_first_seen_ms';

  static const String playerName = 'player_name';

  // Daily challenge
  static const String dailyChallengeDate = 'daily_challenge_date';
  static const String dailyChallengeAttempts = 'daily_challenge_attempts';

  // Time Attack collector badges (string list of badge ids)
  static const String timeAttackBadges = 'time_attack_badges';

  // Analytics (local stub)
  static const String analyticsFirstOpen = 'analytics_first_open_ms';
  static const String analyticsLastActiveDay = 'analytics_last_active_day';
  static const String analyticsDauDays = 'analytics_dau_days';
}