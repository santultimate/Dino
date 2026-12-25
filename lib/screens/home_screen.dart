//lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/coin_service.dart';
import '../services/shop_service.dart';
import '../services/score_service.dart';
import '../services/ad_service.dart';
import '../utils/game_constants.dart';
import '../widgets/ad_banner.dart';
import 'game_mode_service.dart';
import 'leaderboard_screen.dart';
import 'settings_screen.dart';
import 'shop_screen.dart';
import 'about_screen.dart';
import '../models/game_mode.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _titleAnimationController;
  late Animation<double> _titleScaleAnimation;
  late Animation<Offset> _titleOffsetAnimation;

  bool _showContent = false;
  bool _showBestScoreButton = false;
  int _bestScore = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBestScore();
    _setupAnimations();
    _triggerContentAppearance();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Recharger le meilleur score quand on revient du jeu
    _loadBestScore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Recharger les scores quand l'app revient au premier plan
    if (state == AppLifecycleState.resumed) {
      _loadBestScore();
    }
  }

  Future<void> _loadBestScore() async {
    try {
      final scoreService = context.read<ScoreService>();
      final bestScore = await scoreService.getBestScore(GameMode.infinite);
      if (mounted) {
        setState(() {
          _bestScore = bestScore;
        });
      }
    } catch (e) {
      debugPrint('❌ Error loading best score: $e');
    }
  }

  void _setupAnimations() {
    _titleAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _titleScaleAnimation = Tween<double>(begin: 0.5, end: 1).animate(
      CurvedAnimation(
        parent: _titleAnimationController,
        curve: Curves.elasticOut,
      ),
    );

    _titleOffsetAnimation = Tween<Offset>(
      begin: const Offset(0, -0.5),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _titleAnimationController,
        curve: Curves.easeOutBack,
      ),
    );

    _titleAnimationController.forward();
  }

  void _triggerContentAppearance() {
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _showContent = true);
    });

    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _showBestScoreButton = true);
    });
  }

  void _navigateToGame(GameMode mode) {
    final modeService = context.read<GameModeService>();
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => modeService.screenFor(mode),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  void _navigateToSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  void _navigateToShop() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ShopScreen()),
    );
  }

  Future<void> _claimDaily(CoinService coins) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await coins.claimDailyReward()) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('+${CoinService.dailyRewardAmount} pièces !'),
        ),
      );
    }
  }

  void _openScores() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LeaderboardScreen()),
    );
  }

  Widget _buildModeButton(
    String label,
    IconData icon,
    int delay,
    VoidCallback onTap,
  ) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 500 + delay),
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 30 * (1 - value)),
            child: child,
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: ElevatedButton.icon(
          icon: Icon(icon, size: 28, color: Colors.white),
          label: Text(
            label,
            style: const TextStyle(fontSize: 18, color: Colors.white),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green.shade700,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 6,
          ),
          onPressed: onTap,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _titleAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shopService = context.watch<ShopService>();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/start_screen_image.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(GamePositions.homeScreenPadding),
            child: Column(
              children: [
                // AppBar avec boutons
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Bouton boutique avec coins
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.amber, width: 2),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.shopping_cart,
                            color: Colors.amber,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '💰 ${shopService.currentCoins}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Boutons paramètres et à propos côte à côte
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.settings,
                            color: Colors.white,
                            size: 28,
                          ),
                          onPressed: _navigateToSettings,
                        ),
                        const SizedBox(
                          width: 4,
                        ), // Espace réduit entre les boutons
                        IconButton(
                          icon: const Icon(
                            Icons.info_outline,
                            color: Colors.white,
                            size: 28,
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const AboutScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 8),
                Consumer<CoinService>(
                  builder: (context, coins, _) =>
                      coins.isReady && coins.canClaimDaily
                          ? FilledButton.icon(
                              onPressed: () => _claimDaily(coins),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.amber.shade700,
                                foregroundColor: Colors.black,
                              ),
                              icon: const Icon(Icons.card_giftcard),
                              label: const Text(
                                'Cadeau du jour : '
                                '+${CoinService.dailyRewardAmount} pièces',
                              ),
                            )
                          : const SizedBox.shrink(),
                ),

                const Spacer(),

                // Titre du jeu avec animation
                SlideTransition(
                  position: _titleOffsetAnimation,
                  child: ScaleTransition(
                    scale: _titleScaleAnimation,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.greenAccent, width: 3),
                      ),
                      child: const Text(
                        'DINO RUNNER',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.greenAccent,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: GamePositions.homeScreenTitleSpacing),

                // Boutons de jeu avec animation
                if (_showContent) ...[
                  _buildModeButton(
                    'Mode Infini',
                    Icons.all_inclusive,
                    0,
                    () => _navigateToGame(GameMode.infinite),
                  ),
                  _buildModeButton(
                    'Contre la montre',
                    Icons.timer,
                    100,
                    () => _navigateToGame(GameMode.timeAttack),
                  ),
                  _buildModeButton(
                    'Défi quotidien',
                    Icons.calendar_today,
                    200,
                    () => _navigateToGame(GameMode.challenge),
                  ),
                  _buildModeButton(
                    'Mode Hardcore',
                    Icons.whatshot,
                    300,
                    () => _navigateToGame(GameMode.hardcore),
                  ),
                ],

                const SizedBox(height: GamePositions.homeScreenButtonSpacing),

                // Bouton boutique
                if (_showContent)
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 800),
                    builder: (context, value, child) {
                      return Opacity(
                        opacity: value,
                        child: Transform.translate(
                          offset: Offset(0, 30 * (1 - value)),
                          child: child,
                        ),
                      );
                    },
                    child: ElevatedButton.icon(
                      icon: const Icon(
                        Icons.shopping_cart,
                        color: Colors.white,
                      ),
                      label: const Text(
                        'Boutique',
                        style: TextStyle(fontSize: 18, color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange.shade700,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 6,
                      ),
                      onPressed: _navigateToShop,
                    ),
                  ),

                // Bouton meilleur score avec Consumer pour mise à jour automatique
                if (_showBestScoreButton)
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 600),
                    builder: (context, value, child) {
                      return Opacity(
                        opacity: value,
                        child: Transform.scale(
                          scale: 0.8 + (0.2 * value),
                          child: child,
                        ),
                      );
                    },
                    child: Consumer<ScoreService>(
                      builder: (context, scoreService, child) {
                        return FutureBuilder<int>(
                          future: scoreService.getBestScore(GameMode.infinite),
                          builder: (context, snapshot) {
                            final bestScore = snapshot.data ?? _bestScore;
                            return TextButton.icon(
                              icon: const Icon(
                                Icons.emoji_events,
                                color: Colors.amber,
                              ),
                              label: Text(
                                'Meilleur score : $bestScore',
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onPressed: () {
                                _openScores();
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),

                const SizedBox(height: GamePositions.homeScreenButtonSpacing),

                // Bannière publicitaire en bas
                if (_showContent)
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 1000),
                    builder: (context, value, child) {
                      return Opacity(
                        opacity: value,
                        child: Transform.translate(
                          offset: Offset(0, 20 * (1 - value)),
                          child: child,
                        ),
                      );
                    },
                    child: Consumer<AdService>(
                      builder: (context, adService, child) {
                        return AdBanner(
                          adService: adService,
                          height: 50,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                        );
                      },
                    ),
                  ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
