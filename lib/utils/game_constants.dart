// lib/utils/game_constants.dart

/// Constantes du jeu
class GameConstants {
  // Vitesse et physique
  static const double initialSpeed = 0.006;

  /// Infinite starts faster than [initialSpeed]: the jump has a fixed airtime
  /// (~0.78s), so a slow ground speed means the dino lands back on the cactus.
  static const double infiniteInitialSpeed = 0.0075;

  /// Speeds are in screen-widths per frame. Below this logical width they are
  /// scaled up so the pixel speed (and thus jump clearance) never drops.
  static const double referenceScreenWidth = 400;

  /// Softer gravity for Infinite (kid-friendly): ~0.9s above the cactus
  /// instead of ~0.78s. Hardcore keeps [gravity].
  static const double infiniteGravity = 12.0;
  static const double speedIncrement = 0.0005;
  static const int levelUpInterval =
      180; // ~3s at 60fps (score ticks each frame)

  // Collision bounds (fallback when screen width unknown)
  static const double dinoHitX = 0.28;
  static const double collisionHalfWidth = 0.055;
  static const double collisionLeftBound = 0.22;
  static const double collisionRightBound = 0.34;
  static const double collisionHeightThreshold = 0.7;

  // Scores
  static const int maxTopScores = 10;
  static const int scorePerObstacle = 1;

  // Timing
  static const int gameLoopInterval = 16; // milliseconds
  static const int jumpDuration = 800; // milliseconds

  // Dimensions
  static const double dinoWidth = 0.15;
  static const double dinoHeight = 0.2;
  static const double obstacleWidth = 0.1;
  static const double obstacleHeight = 0.15;

  // Power-ups
  static const int powerUpSpawnInterval = 50; // obstacles
  static const double powerUpDuration = 5.0; // seconds

  // Audio
  static const double defaultMusicVolume = 0.5;
  static const double defaultEffectsVolume = 0.7;

  // UI
  static const double uiPadding = 16.0;
  static const double buttonHeight = 48.0;
  static const double cardElevation = 4.0;

  // Colors
  static const int primaryColor = 0xFF4CAF50;
  static const int accentColor = 0xFFFF9800;
  static const int backgroundColor = 0xFF121212;
  static const int surfaceColor = 0xFF1E1E1E;

  // Mode-specific constants
  static const double infiniteModeSpeedIncrement = 0.00035;
  static const double timeAttackInitialSpeed = 0.008;
  static const double timeAttackSpeedIncrement = 0.001;
  static const double hardcoreInitialSpeed = 0.012;
  static const double hardcoreSpeedIncrement = 0.002;

  // Time Attack settings
  static const int timeAttackDuration = 60; // seconds
  static const int timeAttackBonusTime = 5; // seconds for power-ups
  /// Extra seconds granted when the player continues after a successful segment.
  static const int timeAttackExtensionSeconds = 30;

  /// Coin cost to extend the chrono (fallback when rewarded ad unavailable).
  static const int timeAttackExtendCoinCost = 50;

  // Daily Challenge settings
  static const int dailyChallengeMaxAttempts = 1;
  static const int dailyChallengeSeed = 42; // Base seed for daily generation

  // Hardcore mode settings
  static const bool hardcoreAllowPowerUps = false;
  static const double hardcoreObstacleFrequency = 1.5; // More obstacles
  static const int hardcoreLevelUpInterval = 5; // Faster level progression

  // Progressive difficulty
  static const double maxSpeedMultiplier = 2.0; // Cap at 2× initial speed
  static const int maxLevel = 50; // Maximum level cap

  // Day/Night cycle (for infinite mode)
  static const int dayNightCycleDuration = 30; // seconds per cycle
  static const double nightModeSpeedMultiplier =
      1.1; // Slightly faster at night

  // Soft-currency economy (tuned for healthy IAP pressure — Jul 2026)
  /// Infinite: coins ≈ score ÷ this, then clamped to [infiniteMaxCoinsPerRun].
  static const int infiniteCoinsScoreDivisor = 20;
  static const int infiniteMaxCoinsPerRun = 35;
  static const int timeAttackCoinsPerObstacle = 1;
  static const int timeAttackMaxCoinsPerRun = 55;

  /// Flat bonus added to daily-challenge score payout.
  static const int dailyChallengeBonusCoins = 8;
  static const int dailyChallengeMaxCoins = 40;
  static const int hardcoreModeCoinsPerObstacle = 2;
  static const int hardcoreMaxCoinsPerRun = 70;

  // Power-up settings per mode
  static const bool infiniteModeAllowAllPowerUps = true;
  static const bool timeAttackAllowTimePowerUps = true;
  static const bool dailyChallengeAllowPowerUps = true;
  static const bool hardcoreModeAllowPowerUps = false;

  // Obstacle spacing (fraction of screen width between spawns)
  static const double obstacleSpawnX = 1.35;
  static const double infiniteMinObstacleGap = 1.45;
  static const double infiniteMaxObstacleGap = 2.15;
  static const double infiniteMinGapFloor = 1.05; // Never tighter than this
  static const double timeAttackMinObstacleGap = 1.35;
  static const double timeAttackMaxObstacleGap = 2.0;
  static const double hardcoreMinObstacleGap = 1.15;
  static const double hardcoreMaxObstacleGap = 1.75;

  // Jump / collision feel
  static const double jumpForce = 5.8;
  static const double gravity = 14.0;
  static const double airborneClearance = 0.15; // clears cactus when above this
}

// Game positioning constants
class GamePositions {
  // Ground level for all game elements
  static const double universalGroundLevel =
      120.0; // Niveau de sol plus bas pour descendre les personnages

  // Dino position (hauteur 80px)
  static const double dinoLeftPosition = 80.0;
  static const double dinoGroundLevel =
      universalGroundLevel; // Utilise le niveau universel
  static const double dinoJumpMultiplier = 70.0;

  // Obstacle position (hauteur 60px)
  static const double obstacleGroundLevel =
      universalGroundLevel; // Utilise le niveau universel
  static const double obstacleWidthMultiplier = 0.8;

  // Power-up position
  static const double powerUpGroundLevel =
      universalGroundLevel + 30.0; // Légèrement plus haut
  static const double powerUpWidthMultiplier = 0.8;

  // Cloud position
  static const double cloudTopPosition = 50.0;
  static const double cloudWidthMultiplier = 0.8;

  // Menu d'accueil positions
  static const double homeScreenPadding = 24.0;
  static const double homeScreenButtonSpacing = 20.0;
  static const double homeScreenTitleSpacing = 40.0;

  // UI Elements positions
  static const double uiTopPadding = 40.0;
  static const double uiLeftPadding = 20.0;
  static const double uiRightPadding = 20.0;
  static const double uiBottomPadding = 20.0;

  // Game HUD positions
  static const double hudTopPosition = 50.0;
  static const double hudLeftPosition = 20.0;
  static const double hudRightPosition = 20.0;
}
