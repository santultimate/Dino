import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../widgets/dino.dart';
import '../../widgets/obstacle.dart';
import '../../widgets/power_up.dart';
import '../../utils/sound_manager.dart';
import '../../utils/game_constants.dart';
import '../../utils/collision_helper.dart';
import '../../utils/game_physics.dart';
import '../../widgets/game_over_dialog.dart';
import '../../models/power_up_type.dart';
import '../../models/time_attack_badge.dart';
import '../../widgets/background_parallax.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import '../../services/ad_service.dart';
import '../../services/analytics_service.dart';
import '../../services/shop_service.dart';
import '../../services/time_attack_badge_service.dart';
import '../../models/game_mode.dart';

class GameScreen extends StatefulWidget {
  final GameMode mode;
  const GameScreen({super.key, required this.mode});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  double dinoY = 0; // 0 = sol, positif = en l'air
  bool isJumping = false;
  int score = 0;
  int bestScore = 0;
  double obstacleX = 1.4;
  double distanceSinceRespawn = 0;
  double nextObstacleGap = GameConstants.timeAttackMaxObstacleGap;
  bool waitingForGap = false;
  double landscapeScroll = 0;
  double _screenWidth = 400;
  bool gameStarted = false;
  bool isPaused = false;
  bool isGameOver = false;
  int level = 1;
  List<int> topScores = [];

  // Time Attack specific variables
  int remainingTime = GameConstants.timeAttackDuration;
  double speed = GameConstants.timeAttackInitialSpeed;
  double scoreMultiplier = 1.0;
  bool hasTimeBonus = false;
  bool hasSpeedBoost = false;
  bool hasCoinMultiplier = false;
  Timer? timeBonusTimer;
  Timer? speedBoostTimer;
  Timer? coinMultiplierTimer;
  int coinsEarned = 0; // Coins earned during this run (cashed on Terminer / crash)

  /// How many times the player continued (+time) this run.
  int extensionsCount = 0;

  /// Segments survived (timer hit 0 without crashing).
  int segmentsCompleted = 0;

  /// Elapsed play seconds this run (countdown ticks).
  int elapsedSeconds = 0;

  /// True while the continue/congrats dialog is open between segments.
  bool awaitingContinue = false;

  bool _coinsCashedOut = false;
  List<TimeAttackBadge> _newBadges = [];
  List<TimeAttackBadge> _unlockedBadges = [];

  // Power-up system
  final List<double> powerUpXs = [];
  final List<PowerUpType> powerUpTypes = [];
  final Random _random = Random();

  late AnimationController _jumpController;
  late SharedPreferences _prefs;
  final SoundManager _soundManager = SoundManager();
  final TimeAttackBadgeService _badgeService = TimeAttackBadgeService.instance;
  Timer? gameTimer;
  Timer? countdownTimer;

  @override
  void initState() {
    super.initState();
    _initGame();
    _jumpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..addListener(_handleJumpAnimation);
  }

  Future<void> _initGame() async {
    _prefs = await SharedPreferences.getInstance();
    bestScore = _prefs.getInt('bestScoreTimeAttack') ?? 0;
    topScores = List<int>.from(
      jsonDecode(_prefs.getString('topScoresTimeAttack') ?? '[]'),
    );
    await _badgeService.load();
    _refreshUnlockedBadges();
    await _soundManager.initialize();
    if (mounted) setState(() {});
  }

  void _refreshUnlockedBadges() {
    _unlockedBadges =
        TimeAttackBadge.values
            .where((b) => _badgeService.isUnlocked(b))
            .toList();
  }

  int get _totalSurvivedSeconds =>
      GameConstants.timeAttackDuration +
      extensionsCount * GameConstants.timeAttackExtensionSeconds;

  void _handleJumpAnimation() {
    if (!isJumping) return;
    // 0→1 controller maps to a clean up-then-down arc (positive = up)
    final jumpHeight = GamePhysics.calculateJumpHeight(_jumpController.value);
    setState(() => dinoY = jumpHeight);

    if (_jumpController.isCompleted) {
      _jumpController.reset();
      isJumping = false;
      setState(() => dinoY = 0);
    }
  }

  void _startGame() {
    if (gameStarted) return;
    gameStarted = true;
    isGameOver = false;
    awaitingContinue = false;
    _coinsCashedOut = false;
    obstacleX = GameConstants.obstacleSpawnX;
    score = 0;
    coinsEarned = 0;
    level = 1;
    speed = GameConstants.timeAttackInitialSpeed;
    scoreMultiplier = 1.0;
    remainingTime = GameConstants.timeAttackDuration;
    extensionsCount = 0;
    segmentsCompleted = 0;
    elapsedSeconds = 0;
    _newBadges = [];
    distanceSinceRespawn = 0;
    nextObstacleGap = GameConstants.timeAttackMinObstacleGap +
        _random.nextDouble() *
            (GameConstants.timeAttackMaxObstacleGap -
                GameConstants.timeAttackMinObstacleGap);
    waitingForGap = false;
    powerUpXs.clear();
    powerUpTypes.clear();
    _clearTimeBonus();
    _clearSpeedBoost();
    _clearCoinMultiplier();
    _refreshUnlockedBadges();

    _soundManager.playBackgroundMusic();
    _startGameLoop();
    _startCountdown();
  }

  void _startGameLoop() {
    gameTimer?.cancel();
    gameTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (!isPaused && !awaitingContinue && !isGameOver && mounted) {
        setState(() {
          final move = speed * (hasSpeedBoost ? 1.2 : 1.0);
          landscapeScroll += move;

          if (waitingForGap) {
            distanceSinceRespawn += move;
            if (distanceSinceRespawn >= nextObstacleGap) {
              obstacleX = GameConstants.obstacleSpawnX;
              waitingForGap = false;
              distanceSinceRespawn = 0;
            }
          } else {
            obstacleX -= move;

            if (obstacleX < -0.4) {
              score += (1 * scoreMultiplier).round();

              int coinsToEarn = GameConstants.timeAttackCoinsPerObstacle;
              if (hasCoinMultiplier) {
                coinsToEarn *= 2;
              }
              coinsEarned = (coinsEarned + coinsToEarn)
                  .clamp(0, GameConstants.timeAttackMaxCoinsPerRun);

              if (score % GameConstants.levelUpInterval == 0) {
                speed += GameConstants.timeAttackSpeedIncrement;
                level++;
              }

              waitingForGap = true;
              distanceSinceRespawn = 0;
              final shrink = (level - 1) * 0.01;
              final minGap = (GameConstants.timeAttackMinObstacleGap - shrink)
                  .clamp(1.05, GameConstants.timeAttackMinObstacleGap);
              final maxGap = GameConstants.timeAttackMaxObstacleGap - shrink * 0.4;
              nextObstacleGap =
                  minGap + _random.nextDouble() * (maxGap - minGap).clamp(0.3, 1.0);
            }
          }

          // Update power-ups
          for (int i = 0; i < powerUpXs.length; i++) {
            powerUpXs[i] -= move;
          }
          powerUpXs.removeWhere((x) => x < -0.5);
          for (int i = powerUpTypes.length - 1; i >= 0; i--) {
            if (powerUpXs.length <= i) {
              powerUpTypes.removeAt(i);
            }
          }

          // Check power-up collisions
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

          // Spawn power-ups occasionally (not every frame)
          if (score > 0 &&
              score % 12 == 0 &&
              powerUpXs.isEmpty &&
              !waitingForGap) {
            powerUpXs.add(GameConstants.obstacleSpawnX + 0.5);
            powerUpTypes.add(_getRandomPowerUp());
          }

          if (!waitingForGap && _checkCollision()) {
            _soundManager.playCrashSound();
            timer.cancel();
            _onCrash();
          }
        });
      }
    });
  }

  Future<void> _onCrash() async {
    await _finalizeRun(survived: false);
    if (!mounted) return;
    _showEndDialog(survived: false, offerContinue: false);
  }

  void _startCountdown() {
    countdownTimer?.cancel();
    countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isPaused &&
          !awaitingContinue &&
          !isGameOver &&
          mounted) {
        setState(() {
          remainingTime--;
          elapsedSeconds++;

          if (remainingTime <= 0) {
            remainingTime = 0;
            timer.cancel();
            _onSegmentSurvived();
          }
        });
      }
    });
  }

  /// Timer hit 0 — congratulations + offer to prolong the chrono.
  Future<void> _onSegmentSurvived() async {
    if (isGameOver || awaitingContinue) return;
    awaitingContinue = true;
    gameTimer?.cancel();
    countdownTimer?.cancel();
    segmentsCompleted++;
    await _soundManager.pauseBackgroundMusic();

    _newBadges = await _badgeService.evaluateAndUnlock(
      segmentsCompleted: segmentsCompleted,
      extensionsCount: extensionsCount,
      totalSurvivedSeconds: elapsedSeconds,
    );
    _refreshUnlockedBadges();

    if (!mounted) return;
    setState(() {});
    _showEndDialog(survived: true, offerContinue: true);
  }

  PowerUpType _getRandomPowerUp() {
    final powerUps = [
      PowerUpType.speedBoost,
      PowerUpType.healthBoost,
      PowerUpType.doubleCoins, // Add coin multiplier
    ];
    return powerUps[_random.nextInt(powerUps.length)];
  }

  PowerUpType? _getActivePowerUp() {
    if (hasSpeedBoost) return PowerUpType.speedBoost;
    if (hasTimeBonus) return PowerUpType.healthBoost;
    if (hasCoinMultiplier) return PowerUpType.doubleCoins;
    return null;
  }

  void _activateTimeBonus() {
    hasTimeBonus = true;
    remainingTime += GameConstants.timeAttackBonusTime;
    timeBonusTimer?.cancel();
    timeBonusTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => hasTimeBonus = false);
    });
  }

  void _activateSpeedBoost() {
    hasSpeedBoost = true;
    speedBoostTimer?.cancel();
    speedBoostTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => hasSpeedBoost = false);
    });
  }

  void _activateCoinMultiplier() {
    hasCoinMultiplier = true;
    coinMultiplierTimer?.cancel();
    coinMultiplierTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => hasCoinMultiplier = false);
    });
  }

  void _clearTimeBonus() {
    hasTimeBonus = false;
    timeBonusTimer?.cancel();
  }

  void _clearSpeedBoost() {
    hasSpeedBoost = false;
    speedBoostTimer?.cancel();
  }

  void _clearCoinMultiplier() {
    hasCoinMultiplier = false;
    coinMultiplierTimer?.cancel();
  }

  bool _checkCollision() {
    return !waitingForGap &&
        CollisionHelper.hitsObstacle(
          obstacleX: obstacleX,
          dinoY: dinoY,
          screenWidth: _screenWidth,
        );
  }

  void _jump() {
    if (isJumping || !gameStarted || isPaused || awaitingContinue) return;
    isJumping = true;
    _soundManager.playJumpSound();
    HapticFeedback.lightImpact();
    _jumpController.forward(from: 0);
  }

  int _timedRewardPreview() {
    final raw = coinsEarned > 0 ? coinsEarned : score.clamp(1, 40);
    return raw.clamp(1, GameConstants.timeAttackMaxCoinsPerRun);
  }

  Future<void> _cashOutCoins() async {
    if (_coinsCashedOut) return;
    _coinsCashedOut = true;
    final reward = _timedRewardPreview();
    coinsEarned = reward;
    if (!mounted) return;
    await context.read<ShopService>().addCoins(reward, source: 'timed');
  }

  Future<void> _persistScores() async {
    if (score > bestScore) {
      bestScore = score;
      await _prefs.setInt('bestScoreTimeAttack', bestScore);
    }

    topScores.add(score);
    topScores.sort((a, b) => b.compareTo(a));
    if (topScores.length > GameConstants.maxTopScores) {
      topScores = topScores.sublist(0, GameConstants.maxTopScores);
    }
    await _prefs.setString('topScoresTimeAttack', jsonEncode(topScores));
  }

  /// Final end: crash, or player pressed Terminer after surviving.
  Future<void> _finalizeRun({required bool survived}) async {
    if (isGameOver && !awaitingContinue) return;
    isGameOver = true;
    awaitingContinue = false;
    gameTimer?.cancel();
    countdownTimer?.cancel();
    _clearTimeBonus();
    _clearSpeedBoost();
    _clearCoinMultiplier();
    await _soundManager.pauseBackgroundMusic();

    if (survived) {
      _newBadges = await _badgeService.evaluateAndUnlock(
        segmentsCompleted: segmentsCompleted,
        extensionsCount: extensionsCount,
        totalSurvivedSeconds: elapsedSeconds,
      );
      _refreshUnlockedBadges();
    }

    await _cashOutCoins();
    await _persistScores();

    if (!mounted) return;
    setState(() {});
  }

  Future<void> _extendRun({required bool viaAd}) async {
    final adService = context.read<AdService>();
    final shop = context.read<ShopService>();

    var extendVia = viaAd ? 'ad' : 'coins';
    if (viaAd) {
      // Remove-ads purchasers get the extension without watching.
      if (adService.adsRemoved) {
        extendVia = 'ads_removed';
      } else {
        final ok = await adService.showRewardedAd();
        if (!ok) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Pub indisponible. Essaie avec des pièces ou réessaie.',
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
        await AnalyticsService.instance.logRewardedComplete(
          'time_attack_extend',
        );
      }
    } else {
      final spent = await shop.spendCoins(
        GameConstants.timeAttackExtendCoinCost,
        reason: 'time_attack_extend',
      );
      if (!spent) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Pas assez de pièces (${GameConstants.timeAttackExtendCoinCost} 💰).',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }
    }

    if (!mounted) return;
    Navigator.of(context).pop(); // close continue dialog

    extensionsCount++;
    _newBadges = await _badgeService.evaluateAndUnlock(
      segmentsCompleted: segmentsCompleted,
      extensionsCount: extensionsCount,
      totalSurvivedSeconds: elapsedSeconds,
    );
    _refreshUnlockedBadges();

    await AnalyticsService.instance.logEvent(
      'time_attack_extend',
      parameters: {
        'via': extendVia,
        'extensions': extensionsCount,
        'score': score,
      },
    );

    if (!mounted) return;
    setState(() {
      awaitingContinue = false;
      isGameOver = false;
      remainingTime = GameConstants.timeAttackExtensionSeconds;
      // Clear nearby obstacle so the resume isn't an instant crash.
      waitingForGap = true;
      distanceSinceRespawn = 0;
      nextObstacleGap = GameConstants.timeAttackMinObstacleGap;
      obstacleX = GameConstants.obstacleSpawnX;
    });

    await _soundManager.resumeBackgroundMusic();
    _startGameLoop();
    _startCountdown();
  }

  Future<void> _onFinishFromDialog() async {
    await _finalizeRun(survived: true);
  }

  void _showEndDialog({
    required bool survived,
    required bool offerContinue,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => GameOverDialog(
            score: score,
            bestScore: bestScore,
            level: level,
            mode: 'Time Attack',
            isSuccess: survived,
            coinsEarned: _timedRewardPreview(),
            offerContinue: offerContinue && survived,
            extensionSeconds: GameConstants.timeAttackExtensionSeconds,
            continueCoinCost: GameConstants.timeAttackExtendCoinCost,
            extensionsCount: extensionsCount,
            totalSurvivedSeconds: elapsedSeconds > 0
                ? elapsedSeconds
                : _totalSurvivedSeconds,
            newBadges: List.of(_newBadges),
            unlockedBadges: List.of(_unlockedBadges),
            showNameInput: !offerContinue,
            onContinueViaAd: () => _extendRun(viaAd: true),
            onContinueViaCoins: () => _extendRun(viaAd: false),
            onFinish: _onFinishFromDialog,
            onReplay: _resetGame,
            onMenu: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            onSaveScore: (name) async {
              if (kDebugMode) print('Score saved for $name: $score');
            },
          ),
    );
  }

  void _resetGame() {
    Navigator.pop(context);

    if (!mounted) return;
    setState(() {
      gameStarted = false;
      isGameOver = false;
      awaitingContinue = false;
      isPaused = false;
      _coinsCashedOut = false;
      score = 0;
      level = 1;
      dinoY = 0;
      obstacleX = GameConstants.obstacleSpawnX;
      waitingForGap = false;
      distanceSinceRespawn = 0;
      powerUpXs.clear();
      powerUpTypes.clear();
      remainingTime = GameConstants.timeAttackDuration;
      extensionsCount = 0;
      segmentsCompleted = 0;
      elapsedSeconds = 0;
      coinsEarned = 0;
      _newBadges = [];
      _clearTimeBonus();
      _clearSpeedBoost();
      _clearCoinMultiplier();
    });
    _soundManager.resumeBackgroundMusic();
  }

  void _togglePause() {
    setState(() => isPaused = !isPaused);
    isPaused
        ? _soundManager.pauseBackgroundMusic()
        : _soundManager.resumeBackgroundMusic();
  }

  void _applyPowerUp(PowerUpType powerUpType) {
    _soundManager.playCoinSound();

    switch (powerUpType) {
      case PowerUpType.speedBoost:
        _activateSpeedBoost();
        break;
      case PowerUpType.healthBoost:
        _activateTimeBonus();
        break;
      case PowerUpType.doubleCoins:
        _activateCoinMultiplier();
        break;
      default:
        // Handle other power-ups if needed
        break;
    }
  }

  @override
  void dispose() {
    _jumpController.dispose();
    gameTimer?.cancel();
    countdownTimer?.cancel();
    _clearTimeBonus();
    _soundManager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _screenWidth = MediaQuery.sizeOf(context).width;
    final skinId = context.watch<ShopService>().selectedSkin;
    final runVel = (speed / GameConstants.timeAttackInitialSpeed).clamp(1.0, 3.0);
    return GestureDetector(
      onTap: gameStarted ? _jump : _startGame,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            _buildBackground(),
            Positioned(
              left: GamePositions.dinoLeftPosition,
              bottom:
                  GamePositions.dinoGroundLevel +
                  (dinoY * GamePositions.dinoJumpMultiplier),
              child: DinoWidget(
                dinoY: dinoY,
                isJumping: isJumping,
                runVelocity: runVel.toDouble(),
                hasShield: false,
                hasInvincibility: false,
                hasSpeedBoost: hasSpeedBoost,
                hasDoubleCoins: hasCoinMultiplier,
                hasDamageBoost: false,
                activePowerUp: _getActivePowerUp(),
                skinId: skinId,
              ),
            ),
            Positioned(
              left: obstacleX * MediaQuery.of(context).size.width - 30,
              bottom: GamePositions.obstacleGroundLevel,
              child: const ObstacleWidget(positionX: 0),
            ),
            ...powerUpXs.asMap().entries.map(
              (entry) => Positioned(
                left: entry.value * MediaQuery.of(context).size.width - 24,
                bottom: GamePositions.powerUpGroundLevel,
                child: PowerUpWidget(
                  xPosition: 0,
                  powerUpType: powerUpTypes[entry.key],
                ),
              ),
            ),
            _buildHUD(),
            _buildRightControls(),
            if (!gameStarted && !isGameOver) _buildStartButton(),
            if (isPaused && !isGameOver) _buildPauseOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildBackground() {
    return BackgroundParallax(
      isNightMode: false,
      customBackground: context.watch<ShopService>().selectedBackgroundAsset,
      scrollOffset: landscapeScroll,
      parallaxFactor: 0.55,
    );
  }

  Widget _buildHUD() {
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      left: 16,
      right: 96, // leave room for pause + timer column
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Score: $score',
            style: const TextStyle(
              fontSize: 22,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            'Best: $bestScore',
            style: const TextStyle(fontSize: 16, color: Colors.amber),
          ),
          Text(
            'Level: $level',
            style: const TextStyle(fontSize: 15, color: Colors.green),
          ),
          Text(
            '💰 $coinsEarned',
            style: const TextStyle(fontSize: 15, color: Colors.yellow),
          ),
          if (extensionsCount > 0)
            Text(
              '🔁 +$extensionsCount',
              style: const TextStyle(fontSize: 14, color: Colors.orangeAccent),
            ),
          if (_unlockedBadges.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '🏅 ${_unlockedBadges.length}/${TimeAttackBadge.values.length}',
                style: const TextStyle(fontSize: 13, color: Colors.amber),
              ),
            ),
          if (hasSpeedBoost)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '⚡ SPEED',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          if (hasCoinMultiplier)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.yellow.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '💰 x2 COINS',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Pause + timer stacked (never side-by-side) to avoid top-right overlap.
  Widget _buildRightControls() {
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      right: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.black38,
            shape: const CircleBorder(),
            child: IconButton(
              icon: Icon(
                isPaused ? Icons.play_arrow : Icons.pause,
                size: 26,
                color: Colors.white,
              ),
              onPressed: _togglePause,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: remainingTime <= 10 ? Colors.red : Colors.black54,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: hasTimeBonus ? Colors.green : Colors.white,
                width: 2,
              ),
            ),
            child: Text(
              '${remainingTime}s',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: hasTimeBonus ? Colors.green : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStartButton() {
    final badgeCount = _unlockedBadges.length;
    final badgeTotal = TimeAttackBadge.values.length;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'TIME ATTACK',
              style: TextStyle(
                fontSize: 32,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Survis ${GameConstants.timeAttackDuration}s, puis prolonge le chrono '
              'au fur et à mesure pour collectionner des badges !',
              style: TextStyle(fontSize: 15, color: Colors.white70),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: _showBadgeCollection,
              icon: const Icon(Icons.military_tech, color: Colors.amber),
              label: Text(
                'Badges collectionneur ($badgeCount/$badgeTotal)',
                style: const TextStyle(color: Colors.amber),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                padding: const EdgeInsets.symmetric(
                  horizontal: 30,
                  vertical: 15,
                ),
              ),
              onPressed: _startGame,
              child: const Text(
                'START',
                style: TextStyle(fontSize: 18, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showBadgeCollection() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '🏅 Badges Time Attack',
                  style: TextStyle(
                    color: Colors.amber,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Collectionne-les en survivant et en prolongeant le chrono.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.55,
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children:
                        TimeAttackBadge.values.map((badge) {
                          final unlocked = _badgeService.isUnlocked(badge);
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Text(
                              badge.emoji,
                              style: TextStyle(
                                fontSize: 28,
                                color: unlocked ? null : Colors.white24,
                              ),
                            ),
                            title: Text(
                              badge.title,
                              style: TextStyle(
                                color: unlocked ? Colors.white : Colors.white38,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              badge.description,
                              style: TextStyle(
                                color:
                                    unlocked
                                        ? Colors.white60
                                        : Colors.white24,
                                fontSize: 12,
                              ),
                            ),
                            trailing: Icon(
                              unlocked
                                  ? Icons.check_circle
                                  : Icons.lock_outline,
                              color:
                                  unlocked ? Colors.amber : Colors.white24,
                            ),
                          );
                        }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPauseOverlay() {
    return Container(
      color: Colors.black54,
      child: const Center(
        child: Text(
          'PAUSE',
          style: TextStyle(
            color: Colors.white,
            fontSize: 48,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
