import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/game_mode.dart';
import '../../models/game_state.dart';
import '../../services/game_service.dart';
import '../../services/score_service.dart';
import '../../services/shop_service.dart';
import '../../utils/game_constants.dart';
import '../../utils/prefs_keys.dart';
import '../../utils/sound_manager.dart';
import '../../widgets/background_parallax.dart';
import '../../widgets/dino.dart';
import '../../widgets/game_hud.dart';
import '../../widgets/game_over_dialog.dart';
import '../../widgets/obstacle.dart';

class DailyChallengeMode extends StatefulWidget {
  const DailyChallengeMode({super.key});

  @override
  State<DailyChallengeMode> createState() => _DailyChallengeModeState();
}

class _DailyChallengeModeState extends State<DailyChallengeMode>
    with SingleTickerProviderStateMixin {
  late final GameService _gameService;
  late final ScoreService _scoreService;
  late final AnimationController _shakeController;

  // Daily challenge specific variables
  late DailyChallengeConfig _challengeConfig;
  bool _hasAttemptedToday = false;
  int _dailySeed = 0;
  String _challengeDescription = '';
  int _attemptsRemaining = 1;
  bool _gameOverHandled = false;
  int _lastReward = 0;

  @override
  void initState() {
    super.initState();
    _gameService = Provider.of<GameService>(context, listen: false);
    _scoreService = Provider.of<ScoreService>(context, listen: false);

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..addListener(() {
      if (mounted) setState(() {});
    });

    _initializeDailyChallenge();
  }

  Future<void> _initializeDailyChallenge() async {
    await _generateDailyChallenge();
    await _gameService.initialize(mode: GameMode.challenge);
    if (!mounted) return;
    _gameService.addListener(_gameStateListener);
  }

  Future<void> _generateDailyChallenge() async {
    // Generate daily seed based on current date
    final now = DateTime.now();
    _dailySeed = now.year * 10000 + now.month * 100 + now.day;

    // Create random generator with daily seed
    final random = Random(_dailySeed);

    // Generate challenge configuration
    _challengeConfig = _generateChallengeConfig(random);
    _challengeDescription = _generateChallengeDescription();

    // Check if user has already attempted today
    await _checkDailyAttempt();
  }

  DailyChallengeConfig _generateChallengeConfig(Random random) {
    final challengeTypes = [
      ChallengeType.speedFixed,
      ChallengeType.rareObstacles,
      ChallengeType.manyObstacles,
      ChallengeType.noDoubleJumps,
      ChallengeType.precisionRequired,
      ChallengeType.timeLimit,
    ];

    final selectedType = challengeTypes[random.nextInt(challengeTypes.length)];

    switch (selectedType) {
      case ChallengeType.speedFixed:
        return DailyChallengeConfig(
          type: selectedType,
          fixedSpeed: 0.008 + (random.nextDouble() * 0.006),
          obstacleFrequency: 0.02,
          allowDoubleJumps: true,
          timeLimit: null,
          targetScore: 30 + random.nextInt(20),
        );

      case ChallengeType.rareObstacles:
        return DailyChallengeConfig(
          type: selectedType,
          fixedSpeed: null,
          obstacleFrequency: 0.005, // Very rare
          allowDoubleJumps: true,
          timeLimit: null,
          targetScore: 20 + random.nextInt(15),
        );

      case ChallengeType.manyObstacles:
        return DailyChallengeConfig(
          type: selectedType,
          fixedSpeed: null,
          obstacleFrequency: 0.05, // Many obstacles
          allowDoubleJumps: true,
          timeLimit: null,
          targetScore: 50 + random.nextInt(30),
        );

      case ChallengeType.noDoubleJumps:
        return DailyChallengeConfig(
          type: selectedType,
          fixedSpeed: null,
          obstacleFrequency: 0.03,
          allowDoubleJumps: false,
          timeLimit: null,
          targetScore: 25 + random.nextInt(20),
        );

      case ChallengeType.precisionRequired:
        return DailyChallengeConfig(
          type: selectedType,
          fixedSpeed: null,
          obstacleFrequency: 0.025,
          allowDoubleJumps: true,
          timeLimit: null,
          targetScore: 40 + random.nextInt(25),
        );

      case ChallengeType.timeLimit:
        return DailyChallengeConfig(
          type: selectedType,
          fixedSpeed: null,
          obstacleFrequency: 0.03,
          allowDoubleJumps: true,
          timeLimit: 45 + random.nextInt(30), // 45-75 seconds
          targetScore: 35 + random.nextInt(25),
        );
    }
  }

  String _generateChallengeDescription() {
    switch (_challengeConfig.type) {
      case ChallengeType.speedFixed:
        return 'Speed locked at ${(_challengeConfig.fixedSpeed! * 1000).round()} units\nTarget: ${_challengeConfig.targetScore} obstacles';
      case ChallengeType.rareObstacles:
        return 'Obstacles are very rare\nTarget: ${_challengeConfig.targetScore} obstacles';
      case ChallengeType.manyObstacles:
        return 'Obstacles everywhere!\nTarget: ${_challengeConfig.targetScore} obstacles';
      case ChallengeType.noDoubleJumps:
        return 'No consecutive jumps allowed\nTarget: ${_challengeConfig.targetScore} obstacles';
      case ChallengeType.precisionRequired:
        return 'Perfect timing required\nTarget: ${_challengeConfig.targetScore} obstacles';
      case ChallengeType.timeLimit:
        return '${_challengeConfig.timeLimit}s time limit\nTarget: ${_challengeConfig.targetScore} obstacles';
    }
  }

  static const int _maxDailyAttempts = 1;

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _checkDailyAttempt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDate = prefs.getString(PrefsKeys.dailyChallengeDate);
      final today = _todayKey();
      if (savedDate != today) {
        await prefs.setString(PrefsKeys.dailyChallengeDate, today);
        await prefs.setInt(PrefsKeys.dailyChallengeAttempts, 0);
        _hasAttemptedToday = false;
        _attemptsRemaining = _maxDailyAttempts;
      } else {
        final used = prefs.getInt(PrefsKeys.dailyChallengeAttempts) ?? 0;
        _hasAttemptedToday = used >= _maxDailyAttempts;
        _attemptsRemaining = (_maxDailyAttempts - used).clamp(0, _maxDailyAttempts);
      }
    } catch (_) {
      _hasAttemptedToday = false;
      _attemptsRemaining = _maxDailyAttempts;
    }
  }

  Future<void> _persistAttempt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final today = _todayKey();
      await prefs.setString(PrefsKeys.dailyChallengeDate, today);
      final used = (prefs.getInt(PrefsKeys.dailyChallengeAttempts) ?? 0) + 1;
      await prefs.setInt(PrefsKeys.dailyChallengeAttempts, used);
      _hasAttemptedToday = used >= _maxDailyAttempts;
      _attemptsRemaining = (_maxDailyAttempts - used).clamp(0, _maxDailyAttempts);
    } catch (_) {}
  }

  void _gameStateListener() {
    if (!mounted) return;
    if (_gameService.state == GameState.gameOver) {
      _handleGameOver();
    }
    setState(() {});
  }

  Future<void> _handleGameOver() async {
    if (_gameOverHandled) return;
    _gameOverHandled = true;
    _shakeController.forward(from: 0);
    await _persistAttempt();

    final reward = (_gameService.currentScore +
            GameConstants.dailyChallengeBonusCoins)
        .clamp(1, GameConstants.dailyChallengeMaxCoins);
    _lastReward = reward;
    if (mounted) {
      await context.read<ShopService>().addCoins(
            reward,
            source: 'daily_challenge',
          );
    }

    await _scoreService.saveScore(
      mode: GameMode.challenge,
      score: _gameService.currentScore,
      level: _gameService.level,
    );
    if (!mounted) return;
    SoundManager().playGameOverSound();
    _showGameOverDialog();
  }

  void _showGameOverDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => GameOverDialog(
            score: _gameService.currentScore,
            bestScore: 0, // Will be updated with actual value
            mode: 'Daily Challenge',
            level: _gameService.level,
            coinsEarned: _lastReward,
            onReplay: _restartGame,
            onMenu: () {
              Navigator.of(context).pop(); // Close dialog
              Navigator.of(context).pop(); // Go back to menu
            },
            onSaveScore: (name) async {
              // Handle score saving if needed
            },
          ),
    );
  }

  Future<void> _restartGame() async {
    if (!mounted) return;
    Navigator.of(context).pop(); // Fermer le dialog
    if (_attemptsRemaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Plus de tentatives aujourd\'hui. Revenez demain !'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    _gameOverHandled = false;
    _lastReward = 0;
    await _gameService.reset();
    if (mounted) setState(() {});
  }

  void _jump() {
    if (_gameService.state == GameState.ready) {
      if (_hasAttemptedToday || _attemptsRemaining <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Défi déjà tenté aujourd\'hui. Revenez demain !'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      _gameService.start();
      SoundManager().initialize();
      SoundManager().playBackgroundMusic();
    }
    _gameService.jump();
    SoundManager().playJumpSound();
    HapticFeedback.lightImpact();
  }

  @override
  void dispose() {
    _gameService.removeListener(_gameStateListener);
    _shakeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gameState = _gameService.state;

    return Scaffold(
      backgroundColor: Colors.blueGrey[900],
      body: GestureDetector(
        onTap: _jump,
        child: Stack(
          children: [
            _buildBackground(),
            _buildShakeContent(),
            _buildHUD(gameState),
            if (gameState == GameState.ready) _buildStartMessage(),
          ],
        ),
      ),
    );
  }

  Widget _buildBackground() {
    return BackgroundParallax(
      isNightMode: false,
      customBackground: context.watch<ShopService>().selectedBackgroundAsset,
      scrollOffset: _gameService.landscapeScroll,
      parallaxFactor: 0.5,
    );
  }

  Widget _buildShakeContent() {
    final skinId = context.watch<ShopService>().selectedSkin;
    final screenW = MediaQuery.sizeOf(context).width;
    _gameService.updateScreenWidth(screenW);
    final runVel =
        (_gameService.speed / 0.007).clamp(1.0, 3.0);
    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, child) {
        final shakeOffset =
            _shakeController.value * 10 * (1 - _shakeController.value);
        return Transform.translate(
          offset: Offset(shakeOffset, 0),
          child: child,
        );
      },
      child: Stack(
        children: [
          // Dino player
          Positioned(
            left: GamePositions.dinoLeftPosition,
            bottom:
                GamePositions.dinoGroundLevel +
                (_gameService.dinoPosition * GamePositions.dinoJumpMultiplier),
            child: DinoWidget(
              dinoY: _gameService.dinoPosition,
              isJumping: _gameService.isJumping,
              runVelocity: runVel.toDouble(),
              skinId: skinId,
            ),
          ),

          // Obstacle
          Positioned(
            left:
                _gameService.obstaclePosition *
                    MediaQuery.of(context).size.width -
                30,
            bottom: GamePositions.obstacleGroundLevel,
            child: ObstacleWidget(
              positionX: 0,
              assetPath: _getObstacleAsset(_gameService.currentObstacle),
            ),
          ),
        ],
      ),
    );
  }

  String _getObstacleAsset(dynamic obstacleType) {
    // This is a placeholder - you'll need to implement proper obstacle type handling
    return 'assets/images/cactus.png';
  }

  Widget _buildHUD(GameState gameState) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: GameHUD(
        score: _gameService.currentScore,
        bestScore: 0, // Will be updated with actual value
        level: _gameService.level,
        mode: GameMode.challenge,
        gameState: gameState,
        onPause: _gameService.togglePause,
        onExit: () {
          if (mounted) Navigator.pop(context);
        },
        // Badge stacks under pause/close inside GameHUD (no separate top-right Positioned).
        trailingBadge: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.amber.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '📅 DAILY',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              Text(
                'Attempts: $_attemptsRemaining',
                style: const TextStyle(fontSize: 10, color: Colors.black),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStartMessage() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'DAILY CHALLENGE',
            style: TextStyle(
              fontSize: 32,
              color: Colors.white,
              fontWeight: FontWeight.bold,
              shadows: [
                Shadow(
                  color: Colors.black,
                  blurRadius: 10,
                  offset: Offset(0, 0),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber, width: 2),
            ),
            child: Column(
              children: [
                Text(
                  _challengeDescription,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'Seed: $_dailySeed',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                if (_hasAttemptedToday)
                  const Text(
                    'Already attempted today!',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          if (!_hasAttemptedToday)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                padding: const EdgeInsets.symmetric(
                  horizontal: 30,
                  vertical: 15,
                ),
              ),
              onPressed: () => _jump(),
              child: const Text(
                'START CHALLENGE',
                style: TextStyle(fontSize: 18, color: Colors.black),
              ),
            ),
        ],
      ),
    );
  }

}

// Challenge configuration classes
enum ChallengeType {
  speedFixed,
  rareObstacles,
  manyObstacles,
  noDoubleJumps,
  precisionRequired,
  timeLimit,
}

class DailyChallengeConfig {
  final ChallengeType type;
  final double? fixedSpeed;
  final double obstacleFrequency;
  final bool allowDoubleJumps;
  final int? timeLimit;
  final int targetScore;

  DailyChallengeConfig({
    required this.type,
    this.fixedSpeed,
    required this.obstacleFrequency,
    required this.allowDoubleJumps,
    this.timeLimit,
    required this.targetScore,
  });
}
