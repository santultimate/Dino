import 'dart:math';

import '../models/power_up_type.dart';
import '../utils/collision_helper.dart';
import '../utils/game_constants.dart';
import 'run_config.dart';

/// Things the screen reacts to (sound, vibration, dialogs).
enum RunEvent { jump, obstacleCleared, levelUp, pickup, shieldBroken, targetReached, crash, timeUp }

class RunObstacle {
  RunObstacle(this.x, this.count);

  /// Centre of the first cactus, in screen widths.
  double x;

  /// 1, or 2 cacti side by side.
  final int count;
}

class RunPickup {
  RunPickup(this.x, this.type);
  double x;
  final PowerUpType type;
}

/// One run of the game, without any Flutter dependency: every mode uses it.
/// Time comes only from [update], so pausing means not calling it.
class RunEngine {
  RunEngine(this.config, {Random? random, this.screenWidth = 400})
      : _random = random ?? Random(config.seed),
        speed = config.startSpeed,
        timeLeft = config.duration?.toDouble() {
    _nextGap = _rollGap();
  }

  /// Pixels between the centres of two side by side cacti.
  static const double pairSpacing = 34;

  /// Time left on the ground between two jumps, at least.
  static const double breathingTime = 0.35;

  static const Map<PowerUpType, double> durations = {
    PowerUpType.speedBoost: 10, // double jump
    PowerUpType.healthBoost: 6, // slow motion
    PowerUpType.damageBoost: 5, // invincible
    PowerUpType.doubleCoins: 15,
  };

  final RunConfig config;
  final Random _random;
  double screenWidth;

  double dinoY = 0;
  double velocity = 0;
  double speed;
  double scroll = 0;
  double elapsed = 0;
  double? timeLeft;
  int obstaclesCleared = 0;
  int level = 1;
  bool crashed = false;
  bool timeUp = false;
  bool hasShield = false;

  final List<RunObstacle> obstacles = [];
  final List<RunPickup> pickups = [];
  final Map<PowerUpType, double> _effects = {};
  final List<RunEvent> _events = [];

  double _points = 0;
  double _coins = 0;
  double _travelled = 0;
  double _travelledPickup = 0;
  double _nextGap = 0;
  double _nextPickupGap = 4;
  bool _jumpQueued = false;
  bool _airJumpUsed = false;
  double _grace = 0;

  bool get isOver => crashed || timeUp;
  bool get isJumping => dinoY > 0 || velocity > 0;
  int get score => config.distanceScore ? _points.floor() : obstaclesCleared;
  int get coins => _coins.floor().clamp(0, config.maxCoins);
  bool get targetReached =>
      config.target != null && obstaclesCleared >= config.target!;
  bool get isProtected => _grace > 0 || isActive(PowerUpType.damageBoost);

  bool get isNight {
    if (config.alwaysNight) return true;
    if (config.dayNightCycle) {
      return (elapsed ~/ GameConstants.dayNightCycleDuration).isOdd;
    }
    return config.allowCharges ? false : (level ~/ 3).isOdd;
  }

  bool isActive(PowerUpType type) =>
      type == PowerUpType.shield ? hasShield : secondsLeft(type) > 0;
  double secondsLeft(PowerUpType type) => _effects[type] ?? 0;

  /// Events since the last call.
  List<RunEvent> takeEvents() {
    final events = List.of(_events);
    _events.clear();
    return events;
  }

  /// Screen widths per second, never slower in pixels on narrow phones:
  /// otherwise a jump would land back on the cactus.
  double get widthsPerSecond {
    var value = speed * 60;
    if (screenWidth < GameConstants.referenceScreenWidth) {
      value *= GameConstants.referenceScreenWidth / screenWidth;
    }
    return value;
  }

  double get _airTime => 2 * GameConstants.jumpForce / config.gravity;

  /// Seconds spent high enough to pass over a cactus.
  double get _clearTime {
    const v = GameConstants.jumpForce;
    final d = v * v - 2 * config.gravity * GameConstants.airborneClearance;
    return 2 * sqrt(d) / config.gravity;
  }

  /// Pixels to spare when jumping over [count] cacti at the current speed.
  double clearanceMargin(int count) {
    final needed = 2 *
            (CollisionHelper.dinoHalfWidth(screenWidth) +
                CollisionHelper.obstacleHalfWidth(screenWidth)) *
            screenWidth +
        (count - 1) * pairSpacing;
    return widthsPerSecond * screenWidth * _clearTime - needed;
  }

  void jump() {
    if (isOver) return;
    if (dinoY <= 0 && velocity <= 0) {
      _takeOff(GameConstants.jumpForce);
      _airJumpUsed = false;
    } else if (isActive(PowerUpType.speedBoost) && !_airJumpUsed) {
      _airJumpUsed = true;
      _takeOff(GameConstants.jumpForce * 0.85);
    } else if (velocity < 0 && dinoY < 0.4) {
      _jumpQueued = true; // tapped just before landing
    }
  }

  void _takeOff(double force) {
    velocity = force;
    _events.add(RunEvent.jump);
  }

  void activate(PowerUpType type) {
    if (type == PowerUpType.shield) {
      hasShield = true;
    } else {
      _effects[type] = durations[type]!;
    }
  }

  void update(double dt) {
    if (isOver || dt <= 0) return;
    final step = min(dt, 0.05);
    elapsed += step;
    _grace = max(0, _grace - step);
    _effects.updateAll((_, left) => max(0, left - step));

    // Slow motion slows the jump too, so distances stay the same.
    final worldStep =
        step * (isActive(PowerUpType.healthBoost) ? 0.65 : 1.0);
    _moveDino(worldStep);
    _moveWorld(worldStep);
    if (config.distanceScore) _points += step * 10;
    _collide();
    if (crashed) return;
    _spawn();

    final left = timeLeft;
    if (left != null) {
      timeLeft = max(0, left - step);
      if (timeLeft == 0) {
        timeUp = true;
        _events.add(RunEvent.timeUp);
      }
    }
  }

  void _moveDino(double dt) {
    if (!isJumping) return;
    velocity -= config.gravity * dt;
    dinoY += velocity * dt;
    if (dinoY > 0) return;
    dinoY = 0;
    velocity = 0;
    if (_jumpQueued) {
      _jumpQueued = false;
      jump();
    }
  }

  void _moveWorld(double dt) {
    final delta = widthsPerSecond * dt;
    scroll += delta;
    _travelled += delta;
    _travelledPickup += delta;
    for (final o in obstacles) {
      o.x -= delta;
    }
    for (final p in pickups) {
      p.x -= delta;
    }
    pickups.removeWhere((p) => p.x < -0.4);

    final behind = CollisionHelper.dinoCenterX(screenWidth) -
        CollisionHelper.dinoHalfWidth(screenWidth) -
        CollisionHelper.obstacleHalfWidth(screenWidth);
    for (final o in obstacles) {
      if (_cleared.contains(o)) continue;
      if (o.x + (o.count - 1) * pairSpacing / screenWidth < behind) {
        _cleared.add(o);
        _onCleared();
      }
    }
    obstacles.removeWhere((o) {
      final gone = o.x < -0.4;
      if (gone) _cleared.remove(o);
      return gone;
    });
  }

  final Set<RunObstacle> _cleared = {};

  void _onCleared() {
    final hadTarget = targetReached;
    obstaclesCleared++;
    _points += 5;
    _coins += config.coinsPerObstacle *
        (isActive(PowerUpType.doubleCoins) ? 2 : 1);
    _events.add(RunEvent.obstacleCleared);
    if (!hadTarget && targetReached) _events.add(RunEvent.targetReached);
    if (obstaclesCleared % config.obstaclesPerLevel == 0) {
      level++;
      speed = min(config.maxSpeed, speed + config.speedStep);
      _events.add(RunEvent.levelUp);
    }
  }

  void _collide() {
    if (!isProtected) {
      for (final o in obstacles) {
        for (var i = 0; i < o.count; i++) {
          if (!CollisionHelper.hitsObstacle(
            obstacleX: o.x + i * pairSpacing / screenWidth,
            dinoY: dinoY,
            screenWidth: screenWidth,
          )) {
            continue;
          }
          if (hasShield) {
            hasShield = false;
            _grace = 1;
            _events.add(RunEvent.shieldBroken);
          } else {
            crashed = true;
            _events.add(RunEvent.crash);
          }
          return;
        }
      }
    }
    for (final p in pickups) {
      if (CollisionHelper.hitsPowerUp(
        powerUpX: p.x,
        dinoY: dinoY,
        screenWidth: screenWidth,
      )) {
        pickups.remove(p);
        // Against the clock, this one gives time instead of slowing down.
        if (p.type == PowerUpType.healthBoost && timeLeft != null) {
          timeLeft = timeLeft! + GameConstants.timeAttackBonusTime;
        } else {
          activate(p.type);
        }
        _events.add(RunEvent.pickup);
        return;
      }
    }
  }

  double _rollGap() {
    final tighter = (level - 1) * 0.01;
    final low = max(config.minGap * 0.8, config.minGap - tighter);
    final high = max(low + 0.3, config.maxGap - tighter);
    final wanted = low + _random.nextDouble() * (high - low);
    // Always enough time to land and jump again.
    return max(wanted, widthsPerSecond * (_airTime + breathingTime));
  }

  void _spawn() {
    if (_travelled >= _nextGap) {
      final pair = level >= 3 &&
          clearanceMargin(2) > 45 &&
          _random.nextDouble() < 0.3;
      obstacles.add(
        RunObstacle(GameConstants.obstacleSpawnX, pair ? 2 : 1),
      );
      _travelled = 0;
      _nextGap = _rollGap() + (pair ? pairSpacing / screenWidth : 0);
    }
    if (config.pickups.isNotEmpty &&
        pickups.isEmpty &&
        obstaclesCleared >= 2 &&
        _travelledPickup >= _nextPickupGap) {
      pickups.add(RunPickup(
        GameConstants.obstacleSpawnX + 0.45,
        config.pickups[_random.nextInt(config.pickups.length)],
      ));
      _travelledPickup = 0;
      _nextPickupGap = 5 + _random.nextDouble() * 4;
    }
  }

  /// Continues after a crash: free road and two seconds of protection.
  void revive() {
    crashed = false;
    _clearRoad();
  }

  void extendTime(int seconds) {
    timeUp = false;
    timeLeft = (timeLeft ?? 0) + seconds;
    _clearRoad();
  }

  void _clearRoad() {
    obstacles.clear();
    _cleared.clear();
    _travelled = 0;
    dinoY = 0;
    velocity = 0;
    _jumpQueued = false;
    _grace = 2;
  }
}
