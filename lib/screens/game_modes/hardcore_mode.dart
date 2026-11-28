import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:math';
import '../../utils/game_constants.dart';
import '../../utils/collision_helper.dart';
import '../../utils/sound_manager.dart';
import '../../widgets/background_parallax.dart';
import '../../widgets/cloud.dart' as cloud_widget;
import '../../widgets/dino.dart' as dino_widget;
import '../../widgets/ground.dart' as ground_widget;
import '../../widgets/obstacle.dart' as obstacle_widget;
import '../../services/shop_service.dart';
import '../../widgets/game_over_dialog.dart';

class HardcoreMode extends StatefulWidget {
  const HardcoreMode({super.key});

  @override
  State<HardcoreMode> createState() => _HardcoreModeState();
}

class _HardcoreModeState extends State<HardcoreMode>
    with SingleTickerProviderStateMixin {
  // Player variables — dinoY: 0 = ground, positive = airborne
  double dinoY = 0;
  double jumpVelocity = 0;
  bool isJumping = false;
  bool isDucking = false;

  // Game variables
  List<double> obstacleXs = [2.2, 3.8, 5.5];
  List<double> cloudXs = [1, 2.5, 4];
  int score = 0;
  int highScore = 0;
  int level = 1;
  Timer? gameTimer;
  bool isGameOver = false;
  bool isPaused = false;

  // Hardcore specific variables
  double currentSpeed = GameConstants.hardcoreInitialSpeed;
  double speedMultiplier = 1.0;
  bool isLowLight = false;
  int consecutiveJumps = 0;
  int maxConsecutiveJumps = 2; // Limit consecutive jumps
  int coinsEarned = 0; // Coins earned in hardcore mode
  bool isInvincible = false; // No invincibility in hardcore
  double landscapeScroll = 0;
  double _screenWidth = 400;

  // Difficulty
  late AnimationController difficultyController;
  final Random random = Random();

  // Screen dimensions
  late double screenWidth;
  late double screenHeight;

  @override
  void initState() {
    super.initState();
    _loadHighScore();
    SoundManager().initialize();
    difficultyController =
        AnimationController(vsync: this, duration: const Duration(seconds: 30))
          ..addListener(() {
            if (difficultyController.value >= 1.0) {
              difficultyController.repeat(reverse: true);
            }
          })
          ..forward();

    // Démarrer le jeu automatiquement
    WidgetsBinding.instance.addPostFrameCallback((_) {
      startGame();
      SoundManager().playBackgroundMusic();
    });
  }

  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      highScore = prefs.getInt('highScoreHardcore') ?? 0;
    });
  }

  Future<void> _saveHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('highScoreHardcore', highScore);
  }

  void startGame() {
    gameTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (!isPaused && !isGameOver) {
        _updateGame();
      }
    });
  }

  void _updateGame() {
    setState(() {
      // Jump physics (positive Y = up)
      if (isJumping || dinoY > 0) {
        jumpVelocity -= GameConstants.gravity * 0.016;
        dinoY += jumpVelocity * 0.016;
        if (dinoY <= 0) {
          dinoY = 0;
          jumpVelocity = 0;
          isJumping = false;
          consecutiveJumps = 0;
        }
      }

      // Update obstacles (difficultyController adds up to +50% swing)
      final speed = currentSpeed * (1 + difficultyController.value * 0.5);
      landscapeScroll += speed;
      for (int i = 0; i < obstacleXs.length; i++) {
        obstacleXs[i] -= speed;

        // Reset obstacle when off screen
        if (obstacleXs[i] < -0.5) {
          // Respawn far ahead of the rightmost remaining cactus
          var farthest = GameConstants.obstacleSpawnX;
          for (int j = 0; j < obstacleXs.length; j++) {
            if (j != i && obstacleXs[j] > farthest) {
              farthest = obstacleXs[j];
            }
          }
          final gap = GameConstants.hardcoreMinObstacleGap +
              random.nextDouble() *
                  (GameConstants.hardcoreMaxObstacleGap -
                      GameConstants.hardcoreMinObstacleGap);
          obstacleXs[i] = farthest + gap;
          score++;

          // Earn coins in hardcore mode (most rewarding, hard-capped per run)
          coinsEarned = (coinsEarned + GameConstants.hardcoreModeCoinsPerObstacle)
              .clamp(0, GameConstants.hardcoreMaxCoinsPerRun);

          // Update high score if needed
          if (score > highScore) {
            highScore = score;
            _saveHighScore();
          }

          // Level up faster in hardcore mode
          if (score % GameConstants.hardcoreLevelUpInterval == 0) {
            level++;
            currentSpeed += GameConstants.hardcoreSpeedIncrement;
            speedMultiplier += 0.1;

            // Toggle low light mode every few levels
            if (level % 3 == 0) {
              isLowLight = !isLowLight;
            }
          }
        }

        // Collision: aligned hitboxes
        if (CollisionHelper.hitsObstacle(
              obstacleX: obstacleXs[i],
              dinoY: dinoY,
              screenWidth: _screenWidth,
            ) &&
            !isDucking) {
          endGame();
        }
      }

      // Update clouds
      for (int i = 0; i < cloudXs.length; i++) {
        cloudXs[i] -= speed * 0.5;
        if (cloudXs[i] < -1.2) {
          cloudXs[i] = 2 + random.nextDouble() * 3;
        }
      }
    });
  }

  void jump() {
    if (!isGameOver &&
        !isPaused &&
        consecutiveJumps < maxConsecutiveJumps &&
        dinoY < 0.05) {
      jumpVelocity = GameConstants.jumpForce;
      isJumping = true;
      consecutiveJumps++;
      SoundManager().playJumpSound();
      HapticFeedback.lightImpact();
    }
  }

  void toggleDuck(bool ducking) {
    if (!isJumping && !isGameOver && !isPaused) {
      setState(() {
        isDucking = ducking;
      });
    }
  }

  void togglePause() {
    setState(() {
      isPaused = !isPaused;
      if (isPaused) {
        gameTimer?.cancel();
      } else {
        startGame();
      }
    });
  }

  void endGame() {
    if (isGameOver) return;
    setState(() {
      isGameOver = true;
    });
    gameTimer?.cancel();
    final raw = coinsEarned > 0 ? coinsEarned : (score * 2).clamp(1, 70);
    final reward = raw.clamp(1, GameConstants.hardcoreMaxCoinsPerRun);
    context.read<ShopService>().addCoins(reward, source: 'hardcore');
    coinsEarned = reward;
    SoundManager().playGameOverSound();
    SoundManager().pauseBackgroundMusic();
    HapticFeedback.heavyImpact();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => GameOverDialog(
            score: score,
            bestScore: highScore,
            highScore: highScore,
            level: level,
            mode: 'hardcore',
            coinsEarned: reward,
            showNameInput: false,
            onReplay: () {
              Navigator.pop(context);
              resetGame();
            },
            onMenu: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            onSaveScore: (_) {},
          ),
    );
  }

  void resetGame() {
    setState(() {
      dinoY = 0;
      jumpVelocity = 0;
      obstacleXs = [2.2, 3.8, 5.5];
      cloudXs = [1, 2.5, 4];
      score = 0;
      coinsEarned = 0; // Reset coins
      level = 1;
      currentSpeed = GameConstants.hardcoreInitialSpeed;
      speedMultiplier = 1.0;
      isLowLight = false;
      consecutiveJumps = 0;
      isGameOver = false;
      isJumping = false;
      isDucking = false;
      landscapeScroll = 0;
    });
    difficultyController.reset();
    difficultyController.forward();
    startGame();
  }

  @override
  void dispose() {
    gameTimer?.cancel();
    difficultyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    screenWidth = MediaQuery.of(context).size.width;
    screenHeight = MediaQuery.of(context).size.height;
    _screenWidth = screenWidth;
    final skinId = context.watch<ShopService>().selectedSkin;
    final bg = context.watch<ShopService>().selectedBackgroundAsset;
    final runVel =
        (currentSpeed / GameConstants.hardcoreInitialSpeed).clamp(1.0, 3.5);

    return Scaffold(
      backgroundColor: isLowLight ? Colors.black : const Color(0xFFf7f7f7),
      body: GestureDetector(
        onTap: jump,
        onVerticalDragUpdate: (details) {
          if (details.primaryDelta! > 0) {
            // Swipe down
            toggleDuck(true);
          } else if (details.primaryDelta! < 0) {
            // Swipe up
            toggleDuck(false);
          }
        },
        child: Stack(
          children: [
            // Background with parallax effect
            BackgroundParallax(
              isNightMode: isLowLight,
              customBackground: bg,
              scrollOffset: landscapeScroll,
              parallaxFactor: 0.6,
            ),

            // Background elements with low light effect
            ...cloudXs.map(
              (x) => Positioned(
                left: x * MediaQuery.of(context).size.width * 0.8,
                top: 50,
                child: cloud_widget.CloudWidget(
                  speed: 1.0,
                  initialX: x * MediaQuery.of(context).size.width * 0.8,
                  y: 50,
                ),
              ),
            ),

            // Ground
            const Align(
              alignment: Alignment.bottomCenter,
              child: ground_widget.Ground(),
            ),

            // Dino player
            Positioned(
              left: GamePositions.dinoLeftPosition,
              bottom:
                  GamePositions.dinoGroundLevel +
                  (dinoY * GamePositions.dinoJumpMultiplier),
              child: dino_widget.DinoWidget(
                dinoY: dinoY,
                isDucking: isDucking,
                isJumping: isJumping,
                runVelocity: runVel.toDouble(),
                skinId: skinId,
              ),
            ),

            // Obstacles
            ...obstacleXs.map(
              (x) => Positioned(
                left: x * MediaQuery.of(context).size.width - 30,
                bottom: GamePositions.obstacleGroundLevel,
                child: const obstacle_widget.ObstacleWidget(positionX: 0),
              ),
            ),

            // UI Elements — left score board; mode badge under score (not top-right)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              left: 16,
              right: 72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Score: $score',
                    style: TextStyle(
                      color: isLowLight ? Colors.white : Colors.black87,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      shadows: [
                        Shadow(
                          blurRadius: 2,
                          color: isLowLight ? Colors.black : Colors.white,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'High: $highScore',
                    style: TextStyle(
                      color: isLowLight ? Colors.amber : Colors.orange,
                      fontSize: 16,
                      shadows: [
                        Shadow(
                          blurRadius: 2,
                          color: isLowLight ? Colors.black : Colors.white,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'Level: $level',
                    style: TextStyle(
                      color: isLowLight ? Colors.red : Colors.red[700],
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      shadows: [
                        Shadow(
                          blurRadius: 2,
                          color: isLowLight ? Colors.black : Colors.white,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '💰 $coinsEarned',
                    style: TextStyle(
                      color: isLowLight ? Colors.yellow : Colors.amber[700],
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      shadows: [
                        Shadow(
                          blurRadius: 2,
                          color: isLowLight ? Colors.black : Colors.white,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Text(
                      '💀 HARDCORE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (isLowLight)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '🌙 LOW LIGHT',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Top-right: pause only
            if (!isGameOver)
              Positioned(
                top: MediaQuery.paddingOf(context).top + 8,
                right: 12,
                child: Material(
                  color: Colors.black38,
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: Icon(
                      isPaused ? Icons.play_arrow : Icons.pause,
                      size: 26,
                      color: Colors.white,
                    ),
                    onPressed: togglePause,
                  ),
                ),
              ),

            // Pause overlay
            if (isPaused && !isGameOver)
              Container(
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
              ),

            // Low light overlay
            if (isLowLight)
              Container(
                color: Colors.black.withValues(alpha: 0.3),
                child: const SizedBox.expand(),
              ),
          ],
        ),
      ),
    );
  }
}
