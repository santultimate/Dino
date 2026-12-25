import 'dart:math';

import '../models/game_mode.dart';
import '../models/power_up_type.dart';
import '../utils/game_constants.dart';

/// Rules of one run. Speeds are in screen widths per 1/60 s, gaps in widths.
class RunConfig {
  const RunConfig({
    required this.mode,
    required this.startSpeed,
    required this.speedStep,
    required this.maxSpeed,
    required this.minGap,
    required this.maxGap,
    this.gravity = GameConstants.infiniteGravity,
    this.obstaclesPerLevel = 6,
    this.distanceScore = false,
    this.duration,
    this.pickups = const [],
    this.allowCharges = true,
    this.alwaysNight = false,
    this.dayNightCycle = false,
    this.coinsPerObstacle = 1,
    this.maxCoins = 50,
    this.target,
    this.seed,
    this.description = '',
  });

  final GameMode mode;
  final double startSpeed;
  final double speedStep;
  final double maxSpeed;
  final double minGap;
  final double maxGap;
  final double gravity;
  final int obstaclesPerLevel;

  /// Points for time spent running (10/s) on top of 5 per obstacle.
  final bool distanceScore;

  /// Seconds on the clock, or null for no limit.
  final int? duration;
  final List<PowerUpType> pickups;

  /// Whether power-ups bought in the shop can be used.
  final bool allowCharges;
  final bool alwaysNight;
  final bool dayNightCycle;
  final double coinsPerObstacle;
  final int maxCoins;
  final int? target;
  final int? seed;
  final String description;

  static const infinite = RunConfig(
    mode: GameMode.infinite,
    startSpeed: GameConstants.infiniteInitialSpeed,
    speedStep: 0.0004,
    maxSpeed: 0.0155,
    minGap: 1.0,
    maxGap: 1.8,
    distanceScore: true,
    dayNightCycle: true,
    coinsPerObstacle: 1,
    maxCoins: 60,
    pickups: PowerUpType.values,
    description: 'Cours le plus loin possible : ça accélère sans cesse.',
  );

  static const timeAttack = RunConfig(
    mode: GameMode.timeAttack,
    startSpeed: GameConstants.timeAttackInitialSpeed,
    speedStep: 0.0004,
    maxSpeed: 0.016,
    minGap: 0.9,
    maxGap: 1.6,
    duration: GameConstants.timeAttackDuration,
    coinsPerObstacle: 1,
    maxCoins: GameConstants.timeAttackMaxCoinsPerRun,
    pickups: [
      PowerUpType.speedBoost,
      PowerUpType.healthBoost,
      PowerUpType.doubleCoins,
    ],
    description:
        'Survis ${GameConstants.timeAttackDuration} secondes, puis prolonge '
        'le chrono pour collectionner des badges.',
  );

  static const hardcore = RunConfig(
    mode: GameMode.hardcore,
    startSpeed: GameConstants.hardcoreInitialSpeed,
    speedStep: 0.0007,
    maxSpeed: 0.021,
    minGap: 0.8,
    maxGap: 1.4,
    gravity: GameConstants.gravity,
    obstaclesPerLevel: GameConstants.hardcoreLevelUpInterval,
    allowCharges: false,
    coinsPerObstacle: 2,
    maxCoins: GameConstants.hardcoreMaxCoinsPerRun,
    description: 'Très rapide, sans bonus, et la nuit tombe par moments.',
  );

  /// The same challenge for every player on a given day.
  factory RunConfig.daily(DateTime day) {
    final seed = day.year * 10000 + day.month * 100 + day.day;
    final random = Random(seed);
    final target = 15 + random.nextInt(11);
    RunConfig make({
      required String description,
      double startSpeed = 0.0085,
      double speedStep = 0.0004,
      double minGap = 0.95,
      double maxGap = 1.7,
      int? duration,
      int? goal,
      bool night = false,
      bool bonuses = true,
    }) =>
        RunConfig(
          mode: GameMode.challenge,
          startSpeed: startSpeed,
          speedStep: speedStep,
          maxSpeed: 0.016,
          minGap: minGap,
          maxGap: maxGap,
          duration: duration,
          alwaysNight: night,
          pickups: bonuses
              ? const [PowerUpType.shield, PowerUpType.speedBoost]
              : const [],
          allowCharges: bonuses,
          maxCoins: GameConstants.dailyChallengeMaxCoins,
          target: goal ?? target,
          seed: seed,
          description: '$description\nObjectif : ${goal ?? target} cactus',
        );

    switch (random.nextInt(6)) {
      case 0:
        return make(
          description: 'Vitesse élevée, mais constante.',
          startSpeed: 0.0115,
          speedStep: 0,
        );
      case 1:
        return make(
          description: 'Peu de cactus, mais à toute allure !',
          startSpeed: 0.013,
          minGap: 1.7,
          maxGap: 3.0,
        );
      case 2:
        return make(
          description: 'Des cactus partout !',
          minGap: 0.7,
          maxGap: 1.05,
        );
      case 3:
        return make(description: 'Aucun bonus autorisé.', bonuses: false);
      case 4:
        return make(description: 'Course de nuit.', night: true);
      default:
        final seconds = 45 + random.nextInt(4) * 10;
        return make(
          description: '$seconds secondes au chrono.',
          duration: seconds,
          goal: seconds ~/ 4,
        );
    }
  }
}
