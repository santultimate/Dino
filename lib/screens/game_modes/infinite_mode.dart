import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../widgets/dino.dart';
import '../../widgets/obstacle.dart';
import '../../widgets/power_up.dart';
import '../../widgets/game_over_dialog.dart';
import '../../widgets/background_parallax.dart';
import '../../widgets/cloud.dart';
import '../../models/power_up_type.dart';
import '../../utils/game_constants.dart';
import '../../utils/collision_helper.dart';
import '../../utils/sound_manager.dart';
import '../../services/shop_service.dart';

class InfiniteMode extends StatefulWidget {
  const InfiniteMode({super.key});

  @override
  State<InfiniteMode> createState() => _InfiniteModeState();
}

class _InfiniteModeState extends State<InfiniteMode>
    with SingleTickerProviderStateMixin {
  // Game State — dinoY is height above ground (0 = grounded)
  double dinoY = 0;
  double velocity = 0;
  bool isGameStarted = false;
  bool isJumping = false;
  bool isGameOver = false;
  bool isHit = false;
  int score = 0;
  int highScore = 0;
  int level = 1;
  double currentSpeed = GameConstants.infiniteInitialSpeed;
  bool isNightMode = false;
  double dayNightElapsed = 0;

  // Spacing / spawn (distance in screen-width units)
  double distanceSinceLastObstacle = 0;
  double nextObstacleGap = GameConstants.infiniteMaxObstacleGap;
  double distanceSinceLastPowerUp = 0;
  double nextPowerUpGap = 4.0;
  double landscapeScroll = 0; // défilement du paysage
  double _screenWidth = 400;

  // Power-up system
  bool hasShield = false;
  bool hasSpeedBoost = false;
  bool hasInvincibility = false;
  Timer? shieldTimer;
  Timer? speedBoostTimer;
  Timer? invincibilityTimer;

  final List<double> obstacleXs = [];
  final List<double> powerUpXs = [];
  final List<PowerUpType> powerUpTypes = [];
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  final Random _random = Random();
  bool _reviveAvailable = true;
  bool _coinsCashedOut = false;
  bool _jumpQueued = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _loadHighScore();
    SoundManager().initialize();
  }

  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => highScore = prefs.getInt('highScoreInfinite') ?? 0);
  }

  Future<void> _saveHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('highScoreInfinite', highScore);
  }

  void _startGame() {
    if (isGameStarted) return;
    setState(() {
      isGameStarted = true;
      isGameOver = false;
      isHit = false;
      score = 0;
      _scoreAccumulator = 0;
      level = 1;
      dinoY = 0;
      velocity = 0;
      _jumpQueued = false;
      currentSpeed = GameConstants.infiniteInitialSpeed;
      isNightMode = false;
      dayNightElapsed = 0;
      distanceSinceLastObstacle = 0;
      nextObstacleGap = _rollObstacleGap();
      distanceSinceLastPowerUp = 0;
      nextPowerUpGap = 3.5 + _random.nextDouble() * 2.0;
      landscapeScroll = 0;
      obstacleXs.clear();
      powerUpXs.clear();
      powerUpTypes.clear();
      _clearPowerUps();
    });
    SoundManager().playBackgroundMusic();
    _lastTick = Duration.zero;
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    if (!mounted || !isGameStarted || isGameOver) return;

    final rawDt =
        _lastTick == Duration.zero
            ? 1 / 60
            : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;

    // Clamp dt so hitch frames don't teleport obstacles
    final dt = rawDt.clamp(0.0, 0.033);
    if (dt <= 0) return;

    setState(() => _updateGame(dt));
  }

  void _updateGame(double dt) {
    _updatePhysics(dt);
    _updateObjects(dt);
    _checkCollisions();
    _updateScore(dt);
    _spawnObjects();
    _updateDayNightCycle(dt);
    _updateProgressiveSpeed();
  }

  void _updatePhysics(double dt) {
    if (!isJumping && dinoY <= 0) return;

    velocity -= GameConstants.infiniteGravity * dt;
    dinoY += velocity * dt;

    if (dinoY <= 0) {
      dinoY = 0;
      velocity = 0;
      _jumpQueued = false;
      isJumping = false;
      // Tap made just before landing → jump again right away.
      if (_jumpQueued) {
        _jumpQueued = false;
        _doJump();
      }
    }
  }

  double get _effectiveSpeed {
    var speed = currentSpeed;
    if (hasSpeedBoost) speed *= 1.25;
    if (isNightMode) speed *= GameConstants.nightModeSpeedMultiplier;
    // Narrow phones (e.g. 360dp): keep the same pixel speed as the reference
    // width, otherwise the cactus is too slow to be cleared by a jump.
    if (_screenWidth < GameConstants.referenceScreenWidth) {
      speed *= GameConstants.referenceScreenWidth / _screenWidth;
    }
    return speed;
  }

  void _updateObjects(double dt) {
    // Speeds were tuned as per-frame deltas at ~60fps → scale by dt
    final delta = _effectiveSpeed * (dt * 60);
    distanceSinceLastObstacle += delta;
    distanceSinceLastPowerUp += delta;
    landscapeScroll += delta;

    for (int i = 0; i < obstacleXs.length; i++) {
      obstacleXs[i] -= delta;
    }
    for (int i = 0; i < powerUpXs.length; i++) {
      powerUpXs[i] -= delta;
    }

    for (int i = obstacleXs.length - 1; i >= 0; i--) {
      if (obstacleXs[i] < -0.4) {
        _registerObstacleCleared();
        obstacleXs.removeAt(i);
      }
    }
    for (int i = powerUpXs.length - 1; i >= 0; i--) {
      if (powerUpXs[i] < -0.4) {
        powerUpXs.removeAt(i);
        powerUpTypes.removeAt(i);
      }
    }
  }

  void _checkCollisions() {
    if (!hasInvincibility) {
      for (int i = 0; i < obstacleXs.length; i++) {
        if (CollisionHelper.hitsObstacle(
          obstacleX: obstacleXs[i],
          dinoY: dinoY,
          screenWidth: _screenWidth,
        )) {
          if (hasShield) {
            _removeShield();
            obstacleXs.removeAt(i);
            SoundManager().playHitSound();
            return;
          } else {
            _endGame();
            return;
          }
        }
      }
    }

    for (int i = 0; i < powerUpXs.length; i++) {
      if (CollisionHelper.hitsPowerUp(
        powerUpX: powerUpXs[i],
        dinoY: dinoY,
        screenWidth: _screenWidth,
      )) {
        _applyPowerUp(powerUpTypes[i]);
        powerUpXs.removeAt(i);
        powerUpTypes.removeAt(i);
        break;
      }
    }
  }

  void _applyPowerUp(PowerUpType type) {
    SoundManager().playCoinSound();

    switch (type) {
      case PowerUpType.shield:
        _activateShield();
        break;
      case PowerUpType.speedBoost:
        _activateSpeedBoost();
        break;
      case PowerUpType.healthBoost:
        _activateInvincibility();
        break;
      case PowerUpType.doubleCoins:
      case PowerUpType.damageBoost:
        break;
    }
  }

  void _activateShield() {
    hasShield = true;
    shieldTimer?.cancel();
    shieldTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => hasShield = false);
    });
  }

  void _activateSpeedBoost() {
    hasSpeedBoost = true;
    speedBoostTimer?.cancel();
    speedBoostTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => hasSpeedBoost = false);
    });
  }

  void _activateInvincibility() {
    hasInvincibility = true;
    invincibilityTimer?.cancel();
    invincibilityTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => hasInvincibility = false);
    });
  }

  void _removeShield() {
    hasShield = false;
    shieldTimer?.cancel();
  }

  void _clearPowerUps() {
    hasShield = false;
    hasSpeedBoost = false;
    hasInvincibility = false;
    shieldTimer?.cancel();
    speedBoostTimer?.cancel();
    invincibilityTimer?.cancel();
  }

  double _scoreAccumulator = 0;
  int _lastSavedHighScore = -1;

  void _updateScore(double dt) {
    // Distance score (~10 pts / second at base feel)
    _scoreAccumulator += dt * 10;
    // Bonus when an obstacle is cleared near the dino
    score = _scoreAccumulator.floor();
    if (score > highScore && score != _lastSavedHighScore) {
      highScore = score;
      _lastSavedHighScore = score;
      _saveHighScore();
    }
  }

  void _registerObstacleCleared() {
    _scoreAccumulator += 5;
    score = _scoreAccumulator.floor();
  }

  double _rollObstacleGap() {
    final shrink = (level - 1) * 0.012;
    final minGap = (GameConstants.infiniteMinObstacleGap - shrink).clamp(
      GameConstants.infiniteMinGapFloor,
      GameConstants.infiniteMinObstacleGap,
    );
    final maxGap = (GameConstants.infiniteMaxObstacleGap - shrink * 0.5).clamp(
      minGap + 0.35,
      GameConstants.infiniteMaxObstacleGap,
    );
    return minGap + _random.nextDouble() * (maxGap - minGap);
  }

  void _spawnObjects() {
    if (distanceSinceLastObstacle >= nextObstacleGap) {
      obstacleXs.add(GameConstants.obstacleSpawnX);
      distanceSinceLastObstacle = 0;
      nextObstacleGap = _rollObstacleGap();
    }

    if (distanceSinceLastPowerUp >= nextPowerUpGap &&
        powerUpXs.isEmpty &&
        score > 40) {
      powerUpXs.add(GameConstants.obstacleSpawnX + 0.45);
      powerUpTypes.add(_getRandomPowerUp());
      distanceSinceLastPowerUp = 0;
      nextPowerUpGap = 4.0 + _random.nextDouble() * 3.0;
    }
  }

  PowerUpType _getRandomPowerUp() {
    const powerUps = [
      PowerUpType.shield,
      PowerUpType.speedBoost,
      PowerUpType.healthBoost,
    ];
    return powerUps[_random.nextInt(powerUps.length)];
  }

  PowerUpType? _getActivePowerUp() {
    if (hasShield) return PowerUpType.shield;
    if (hasSpeedBoost) return PowerUpType.speedBoost;
    if (hasInvincibility) return PowerUpType.healthBoost;
    return null;
  }

  void _updateDayNightCycle(double dt) {
    dayNightElapsed += dt;
    if (dayNightElapsed >= GameConstants.dayNightCycleDuration) {
      dayNightElapsed = 0;
      isNightMode = !isNightMode;
    }
  }

  void _updateProgressiveSpeed() {
    final expectedLevel = 1 + score ~/ GameConstants.levelUpInterval;
    if (expectedLevel > level) {
      level = expectedLevel;
      currentSpeed = (GameConstants.infiniteInitialSpeed +
              (level - 1) * GameConstants.infiniteModeSpeedIncrement)
          .clamp(
            GameConstants.infiniteInitialSpeed,
            GameConstants.infiniteInitialSpeed *
                GameConstants.maxSpeedMultiplier,
          );
    }
  }

  void _jump() {
    if (!isGameStarted) {
      _startGame();
      return;
    }
    if (isGameOver) return;
    if (isJumping || dinoY > 0.02) {
      // Forgive early taps: buffer it if the dino is falling and close to
      // the ground, so the jump fires on landing.
      if (velocity < 0 && dinoY < 0.4) _jumpQueued = true;
      return;
    }
    setState(_doJump);
  }

  void _doJump() {
    isJumping = true;
    velocity = GameConstants.jumpForce;
    SoundManager().playJumpSound();
    HapticFeedback.lightImpact();
  }

  int _coinsForScore() => (score ~/ GameConstants.infiniteCoinsScoreDivisor)
      .clamp(1, GameConstants.infiniteMaxCoinsPerRun);

  /// Credits run coins once — deferred until Menu/Replay so revive cannot double-pay.
  Future<void> _cashOutRunCoins() async {
    if (_coinsCashedOut || !mounted) return;
    _coinsCashedOut = true;
    final coins = _coinsForScore();
    await context.read<ShopService>().addCoins(coins, source: 'infinite');
  }

  void _endGame() {
    _ticker.stop();
    _clearPowerUps();
    setState(() {
      isGameOver = true;
      isHit = true;
    });
    final coins = _coinsForScore();
    SoundManager().playGameOverSound();
    SoundManager().pauseBackgroundMusic();
    HapticFeedback.mediumImpact();
    _showGameOverDialog(coinsEarned: coins);
  }

  void _showGameOverDialog({int coinsEarned = 0}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => GameOverDialog(
            score: score,
            bestScore: highScore,
            level: level,
            mode: 'infinite',
            coinsEarned: coinsEarned,
            offerRevive: _reviveAvailable,
            onRevive: () {
              Navigator.of(context).pop();
              _reviveFromAd();
            },
            onReplay: () async {
              await _cashOutRunCoins();
              if (!mounted) return;
              _restartGame();
            },
            onMenu: () async {
              await _cashOutRunCoins();
              if (!mounted) return;
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            onSaveScore: (name) {},
          ),
    );
  }

  void _reviveFromAd() {
    _reviveAvailable = false;
    setState(() {
      isGameOver = false;
      isHit = false;
      // Small invulnerability window after revive
      hasInvincibility = true;
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => hasInvincibility = false);
    });
    SoundManager().resumeBackgroundMusic();
    _ticker.start();
  }

  void _restartGame() {
    Navigator.pop(context);
    _reviveAvailable = true;
    _coinsCashedOut = false;
    setState(() {
      isGameStarted = false;
      isGameOver = false;
      isHit = false;
      score = 0;
      _scoreAccumulator = 0;
      level = 1;
      dinoY = 0;
      velocity = 0;
      _jumpQueued = false;
      currentSpeed = GameConstants.infiniteInitialSpeed;
      isNightMode = false;
      dayNightElapsed = 0;
      distanceSinceLastObstacle = 0;
      nextObstacleGap = _rollObstacleGap();
      distanceSinceLastPowerUp = 0;
      landscapeScroll = 0;
      obstacleXs.clear();
      powerUpXs.clear();
      powerUpTypes.clear();
      _clearPowerUps();
    });
    _startGame();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clearPowerUps();
    SoundManager().dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    _screenWidth = screenW;
    final skinId = context.watch<ShopService>().selectedSkin;
    final bg = context.watch<ShopService>().selectedBackgroundAsset;
    final runVel = (currentSpeed / GameConstants.infiniteInitialSpeed).clamp(
      1.0,
      3.0,
    );

    return GestureDetector(
      onTap: _jump,
      onVerticalDragStart: (_) => _jump(),
      child: Scaffold(
        backgroundColor:
            isNightMode ? Colors.indigo[900] : Colors.blueGrey[900],
        body: Stack(
          children: [
            BackgroundParallax(
              isNightMode: isNightMode,
              customBackground: bg,
              scrollOffset: landscapeScroll,
              parallaxFactor: 0.5,
            ),
            ScrollingClouds(
              speed: currentSpeed * 55,
              isPaused: !isGameStarted || isGameOver,
              cloudCount: 5,
            ),
            Positioned(
              left: GamePositions.dinoLeftPosition,
              bottom:
                  GamePositions.dinoGroundLevel +
                  (dinoY * GamePositions.dinoJumpMultiplier),
              child: DinoWidget(
                dinoY: dinoY,
                isJumping: isJumping,
                isHit: isHit,
                runVelocity: runVel.toDouble(),
                hasShield: hasShield,
                hasInvincibility: hasInvincibility,
                hasSpeedBoost: hasSpeedBoost,
                hasDoubleCoins: false,
                hasDamageBoost: false,
                activePowerUp: _getActivePowerUp(),
                skinId: skinId,
              ),
            ),
            ...obstacleXs.map(
              (x) => Positioned(
                left: x * screenW - 30, // center ~60px cactus on hit X
                bottom: GamePositions.obstacleGroundLevel,
                child: const ObstacleWidget(positionX: 0),
              ),
            ),
            ...powerUpXs.asMap().entries.map(
              (entry) => Positioned(
                left: entry.value * screenW - 24,
                bottom: GamePositions.powerUpGroundLevel,
                child: PowerUpWidget(
                  xPosition: 0,
                  powerUpType: powerUpTypes[entry.key],
                ),
              ),
            ),
            _buildScoreDisplay(),
            _buildPowerUpIndicators(),
            if (!isGameStarted && !isGameOver) _buildStartButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreDisplay() {
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      left: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Score: $score',
            style: const TextStyle(fontSize: 20, color: Colors.white),
          ),
          Text(
            'High: $highScore',
            style: const TextStyle(fontSize: 16, color: Colors.white70),
          ),
          Text(
            'Level: $level',
            style: const TextStyle(fontSize: 16, color: Colors.amber),
          ),
          Text(
            isNightMode ? '🌙 Night' : '☀️ Day',
            style: const TextStyle(fontSize: 14, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildPowerUpIndicators() {
    // Top-right only hosts power-up chips (no pause/badge sharing this corner).
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      right: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasShield) _chip('🛡️ SHIELD', Colors.blue),
          if (hasSpeedBoost) _chip('⚡ SPEED', Colors.green),
          if (hasInvincibility) _chip('💚 INVINCIBLE', Colors.pink),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }

  Widget _buildStartButton() {
    return Center(
      child: ElevatedButton(
        onPressed: _startGame,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        ),
        child: const Text('TAP TO START', style: TextStyle(fontSize: 20)),
      ),
    );
  }
}
