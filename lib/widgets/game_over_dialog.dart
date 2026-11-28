import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/power_up_type.dart';
import '../models/time_attack_badge.dart';
import '../services/ad_service.dart';
import '../services/analytics_service.dart';
import '../services/coin_service.dart';
import '../utils/ad_config.dart';
import '../utils/game_constants.dart';

class GameOverDialog extends StatefulWidget {
  final int score;
  final int? highScore;
  final String mode;
  final int level;
  final FutureOr<void> Function() onReplay;
  final FutureOr<void> Function() onMenu;
  final Function(String) onSaveScore;
  final bool showNameInput;
  final int bestScore;
  final List<PowerUpType>? powerUpsUsed;

  /// Called once after a successful rewarded revive. Parent should dismiss
  /// the dialog and continue the run.
  final VoidCallback? onRevive;

  /// Whether revive via rewarded ad is offered (once per run typically).
  final bool offerRevive;

  /// True when the player finished successfully (e.g. Time Attack timer ended).
  /// Shows congratulations instead of classic Game Over.
  final bool isSuccess;

  /// Coins earned this run (shown on success, optional on failure).
  final int? coinsEarned;

  /// Offer Continuer (+time) after surviving a Time Attack segment.
  final bool offerContinue;

  /// Seconds added when the player continues.
  final int extensionSeconds;

  /// Coin cost fallback to continue without a rewarded ad.
  final int continueCoinCost;

  /// Invoked after a successful rewarded ad — parent resumes with +time.
  final Future<void> Function()? onContinueViaAd;

  /// Invoked after spending coins — parent resumes with +time.
  final Future<void> Function()? onContinueViaCoins;

  /// Cash out / end the run from a continue offer (awards coins, final CTAs).
  final VoidCallback? onFinish;

  /// Badges newly unlocked this segment / run (shown prominently).
  final List<TimeAttackBadge> newBadges;

  /// All badges unlocked so far (collection strip).
  final List<TimeAttackBadge> unlockedBadges;

  /// How many times the chrono was extended this run.
  final int extensionsCount;

  /// Total seconds survived this run (base + extensions).
  final int? totalSurvivedSeconds;

  const GameOverDialog({
    super.key,
    required this.score,
    this.highScore,
    required this.mode,
    required this.level,
    required this.onReplay,
    required this.onMenu,
    required this.onSaveScore,
    this.showNameInput = true,
    required this.bestScore,
    this.powerUpsUsed,
    this.onRevive,
    this.offerRevive = false,
    this.isSuccess = false,
    this.coinsEarned,
    this.offerContinue = false,
    this.extensionSeconds = GameConstants.timeAttackExtensionSeconds,
    this.continueCoinCost = GameConstants.timeAttackExtendCoinCost,
    this.onContinueViaAd,
    this.onContinueViaCoins,
    this.onFinish,
    this.newBadges = const [],
    this.unlockedBadges = const [],
    this.extensionsCount = 0,
    this.totalSurvivedSeconds,
  });

  @override
  State<GameOverDialog> createState() => _GameOverDialogState();
}

class _GameOverDialogState extends State<GameOverDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _opacityAnimation;
  final TextEditingController _nameController = TextEditingController();
  bool _scoreSaved = false;
  bool _busyAd = false;
  bool _coinsClaimed = false;
  bool _reviveUsed = false;
  bool _finished = false;

  bool get _showingContinue => widget.offerContinue && !_finished;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Interstitial only on a final end — not while offering Continuer.
      if (!_showingContinue) {
        context.read<AdService>().showInterstitialAdAfterDelay(
              const Duration(milliseconds: 800),
            );
      }
      AnalyticsService.instance.logEvent(
        widget.isSuccess
            ? (_showingContinue ? 'segment_complete' : 'run_complete')
            : 'game_over',
        parameters: {
          'mode': widget.mode,
          'score': widget.score,
          'level': widget.level,
          'outcome': widget.isSuccess ? 'success' : 'failure',
          if (widget.coinsEarned != null) 'coins': widget.coinsEarned!,
          'extensions': widget.extensionsCount,
          if (widget.totalSurvivedSeconds != null)
            'survived_s': widget.totalSurvivedSeconds!,
        },
      );
    });
  }

  void _initAnimations() {
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _handleSaveScore() {
    if (_scoreSaved) return;

    final name =
        _nameController.text.trim().isEmpty
            ? "Anonyme"
            : _nameController.text.trim();

    widget.onSaveScore(name);
    setState(() => _scoreSaved = true);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Score sauvegardé avec le nom: $name'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _watchForCoins() async {
    if (_busyAd || _coinsClaimed || _showingContinue) return;
    setState(() => _busyAd = true);
    final adService = context.read<AdService>();
    final coins = context.read<CoinService>();

    final ok = await adService.showRewardedAd();
    if (!mounted) return;

    if (ok) {
      await coins.addCoins(
        AdConfig.rewardedCoinAmount,
        source: 'rewarded_game_over',
      );
      await AnalyticsService.instance.logRewardedComplete('game_over_coins');
      if (!mounted) return;
      setState(() {
        _coinsClaimed = true;
        _busyAd = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('+${AdConfig.rewardedCoinAmount} pièces !'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      if (!mounted) return;
      setState(() => _busyAd = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pub indisponible. Réessayez plus tard.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _watchToRevive() async {
    if (_busyAd || _reviveUsed || widget.onRevive == null) return;
    setState(() => _busyAd = true);
    final adService = context.read<AdService>();
    final ok = await adService.showRewardedAd();
    if (!mounted) return;

    if (ok) {
      await AnalyticsService.instance.logRewardedComplete('revive');
      setState(() {
        _reviveUsed = true;
        _busyAd = false;
      });
      widget.onRevive!();
    } else {
      setState(() => _busyAd = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pub indisponible pour revive.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _continueViaAd() async {
    if (_busyAd || widget.onContinueViaAd == null) return;
    setState(() => _busyAd = true);
    try {
      await widget.onContinueViaAd!();
    } finally {
      if (mounted) setState(() => _busyAd = false);
    }
  }

  Future<void> _continueViaCoins() async {
    if (_busyAd || widget.onContinueViaCoins == null) return;
    final coins = context.read<CoinService>();
    if (!coins.canAfford(widget.continueCoinCost)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pas assez de pièces (${widget.continueCoinCost} 💰 requis).',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    setState(() => _busyAd = true);
    try {
      await widget.onContinueViaCoins!();
    } finally {
      if (mounted) setState(() => _busyAd = false);
    }
  }

  void _handleFinish() {
    if (_finished) return;
    setState(() => _finished = true);
    widget.onFinish?.call();
    // Interstitial after cash-out.
    context.read<AdService>().showInterstitialAdAfterDelay(
          const Duration(milliseconds: 600),
        );
    AnalyticsService.instance.logEvent(
      'run_complete',
      parameters: {
        'mode': widget.mode,
        'score': widget.score,
        'outcome': 'success',
        'extensions': widget.extensionsCount,
        if (widget.coinsEarned != null) 'coins': widget.coinsEarned!,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNewHighScore =
        widget.highScore != null && widget.score > widget.highScore!;
    final isNewBestScore = widget.score >= widget.bestScore && !_showingContinue;
    final adsEnabled = context.watch<AdService>().adsEnabled;
    final coinBalance = context.watch<CoinService>().currentCoins;
    final accent = widget.isSuccess ? Colors.amber : Colors.greenAccent;
    final titleText =
        widget.isSuccess ? '🎉 Félicitations !' : '🎮 Game Over';
    final subtitleText =
        widget.isSuccess
            ? (_showingContinue
                ? 'Temps écoulé — tu peux prolonger le chrono !'
                : 'Course terminée — beau parcours !')
            : 'Mode: ${widget.mode} • Niveau ${widget.level}';

    return ScaleTransition(
      scale: _scaleAnimation,
      child: FadeTransition(
        opacity: _opacityAnimation,
        child: AlertDialog(
          backgroundColor: Colors.black.withValues(alpha: 0.9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: accent, width: 2),
          ),
          title: Column(
            children: [
              Text(
                titleText,
                style: TextStyle(
                  color: accent,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              Text(
                subtitleText,
                style: TextStyle(
                  color: accent.withValues(alpha: 0.85),
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
              if (widget.isSuccess) ...[
                const SizedBox(height: 4),
                Text(
                  'Mode: ${widget.mode} • Niveau ${widget.level}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Score: ${widget.score}',
                  style: const TextStyle(
                    fontSize: 24,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (widget.coinsEarned != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _showingContinue
                        ? 'Pièces en jeu: ${widget.coinsEarned}'
                        : 'Pièces gagnées: ${widget.coinsEarned}',
                    style: const TextStyle(
                      fontSize: 18,
                      color: Colors.amber,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (widget.isSuccess) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Prolongations: ${widget.extensionsCount}'
                    '${widget.totalSurvivedSeconds != null ? '  •  Survie: ${widget.totalSurvivedSeconds}s' : ''}',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (!_showingContinue) ...[
                  Text(
                    'Meilleur perso: ${widget.highScore ?? '-'}',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                  Text(
                    'Meilleur score: ${widget.bestScore}',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ],
                if (isNewHighScore || isNewBestScore) ...[
                  const SizedBox(height: 8),
                  if (isNewHighScore)
                    _buildRecordIndicator(
                      'NOUVEAU RECORD PERSO!',
                      Colors.amber,
                    ),
                  if (isNewBestScore)
                    _buildRecordIndicator(
                      'NOUVEAU RECORD!',
                      accent,
                    ),
                ],
                if (widget.newBadges.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Nouveau badge !',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children:
                        widget.newBadges
                            .map((b) => _badgeChip(b, highlight: true))
                            .toList(),
                  ),
                ],
                if (widget.unlockedBadges.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Collection (${widget.unlockedBadges.length}/${TimeAttackBadge.values.length})',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children:
                        widget.unlockedBadges
                            .map((b) => _badgeChip(b, highlight: false))
                            .toList(),
                  ),
                ],
                if (widget.powerUpsUsed != null &&
                    widget.powerUpsUsed!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Power-Ups Utilisés:',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children:
                        widget.powerUpsUsed!
                            .map(
                              (powerUp) => Chip(
                                label: Text(
                                  powerUp.displayName,
                                  style: const TextStyle(color: Colors.black),
                                ),
                                avatar: Image.asset(
                                  powerUp.iconPath,
                                  width: 20,
                                  height: 20,
                                  fit: BoxFit.contain,
                                ),
                                backgroundColor: accent,
                              ),
                            )
                            .toList(),
                  ),
                ],
                if (_showingContinue) ...[
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: _busyAd ? null : _continueViaAd,
                    icon: Icon(
                      context.watch<AdService>().adsRemoved
                          ? Icons.play_arrow
                          : Icons.ondemand_video,
                    ),
                    label: Text(
                      _busyAd
                          ? 'Chargement…'
                          : context.watch<AdService>().adsRemoved
                          ? 'Continuer +${widget.extensionSeconds}s'
                          : 'Continuer +${widget.extensionSeconds}s (pub)',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber.shade700,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busyAd ? null : _continueViaCoins,
                    icon: const Icon(Icons.monetization_on),
                    label: Text(
                      'Continuer +${widget.extensionSeconds}s (${widget.continueCoinCost} 💰)',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.amber,
                      side: const BorderSide(color: Colors.amber),
                      minimumSize: const Size(double.infinity, 44),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Solde: $coinBalance 💰',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busyAd ? null : _handleFinish,
                    child: const Text(
                      'Terminer',
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
                if (!_showingContinue && adsEnabled) ...[
                  const SizedBox(height: 16),
                  if (!_coinsClaimed)
                    OutlinedButton.icon(
                      onPressed: _busyAd ? null : _watchForCoins,
                      icon: const Icon(Icons.ondemand_video),
                      label: Text(
                        _busyAd
                            ? 'Chargement…'
                            : '+${AdConfig.rewardedCoinAmount} pièces (pub)',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.amber,
                        side: const BorderSide(color: Colors.amber),
                        minimumSize: const Size(double.infinity, 44),
                      ),
                    ),
                  if (!widget.isSuccess &&
                      widget.offerRevive &&
                      widget.onRevive != null &&
                      !_reviveUsed) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busyAd ? null : _watchToRevive,
                      icon: const Icon(Icons.favorite),
                      label: Text(
                        _busyAd ? 'Chargement…' : 'Revive (regarder une pub)',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.pinkAccent,
                        side: const BorderSide(color: Colors.pinkAccent),
                        minimumSize: const Size(double.infinity, 44),
                      ),
                    ),
                  ],
                ],
                if (!_showingContinue &&
                    widget.showNameInput &&
                    !_scoreSaved) ...[
                  const SizedBox(height: 20),
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: Colors.white),
                    maxLength: 20,
                    decoration: InputDecoration(
                      hintText: "Entrez votre nom",
                      hintStyle: const TextStyle(color: Colors.white54),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.1),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _handleSaveScore,
                    icon: const Icon(Icons.save_rounded),
                    label: const Text("SAUVEGARDER"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          widget.isSuccess
                              ? Colors.amber.shade700
                              : Colors.greenAccent.shade700,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
                if (_scoreSaved)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle, color: accent),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Score enregistré avec: ${_nameController.text.trim().isEmpty ? "Anonyme" : _nameController.text.trim()}',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actionsAlignment: MainAxisAlignment.spaceAround,
          actions:
              _showingContinue
                  ? const <Widget>[]
                  : [
                    TextButton.icon(
                      onPressed: _busyAd
                          ? null
                          : () async {
                              setState(() => _busyAd = true);
                              try {
                                await widget.onReplay();
                              } finally {
                                if (mounted) setState(() => _busyAd = false);
                              }
                            },
                      icon: const Icon(Icons.replay),
                      label: const Text('REJOUER'),
                      style: TextButton.styleFrom(
                        foregroundColor: accent,
                        textStyle: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _busyAd
                          ? null
                          : () async {
                              setState(() => _busyAd = true);
                              try {
                                await widget.onMenu();
                              } finally {
                                if (mounted) setState(() => _busyAd = false);
                              }
                            },
                      icon: const Icon(Icons.menu),
                      label: const Text('MENU'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white70,
                        textStyle: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
        ),
      ),
    );
  }

  Widget _badgeChip(TimeAttackBadge badge, {required bool highlight}) {
    return Tooltip(
      message: badge.description,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color:
              highlight
                  ? Colors.amber.withValues(alpha: 0.25)
                  : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: highlight ? Colors.amber : Colors.white24,
            width: highlight ? 1.5 : 1,
          ),
        ),
        child: Text(
          '${badge.emoji} ${badge.title}',
          style: TextStyle(
            color: highlight ? Colors.amber : Colors.white70,
            fontSize: 12,
            fontWeight: highlight ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildRecordIndicator(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
