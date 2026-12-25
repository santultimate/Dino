import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/run_config.dart';
import '../game/run_engine.dart';
import '../models/game_mode.dart';
import '../models/power_up_type.dart';
import '../models/time_attack_badge.dart';
import '../services/ad_service.dart';
import '../services/analytics_service.dart';
import '../services/power_up_service.dart';
import '../services/score_service.dart';
import '../services/shop_service.dart';
import '../services/time_attack_badge_service.dart';
import '../utils/game_constants.dart';
import '../utils/prefs_keys.dart';
import '../utils/sound_manager.dart';
import '../widgets/background_parallax.dart';
import '../widgets/cloud.dart';
import '../widgets/dino.dart';
import '../widgets/game_over_dialog.dart';
import '../widgets/obstacle.dart';
import '../widgets/power_up.dart';

enum _Phase { ready, running, paused, over }

/// The game screen of every mode; the rules live in [RunEngine].
class RunScreen extends StatefulWidget {
  const RunScreen({super.key, required this.config, required this.title});

  final RunConfig config;
  final String title;

  @override
  State<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends State<RunScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late RunEngine _engine = RunEngine(widget.config);
  late final Ticker _ticker = createTicker(_onTick);
  final SoundManager _sound = SoundManager();
  final TimeAttackBadgeService _badges = TimeAttackBadgeService.instance;

  // Kept for dispose(), where context can no longer be used.
  late final PowerUpService _powerUps = context.read<PowerUpService>();
  late final ScoreService _scores = context.read<ScoreService>();

  Duration _lastTick = Duration.zero;
  _Phase _phase = _Phase.ready;
  int _best = 0;
  int _bestBefore = 0;
  int _extensions = 0;
  int _segments = 0;
  bool _reviveUsed = false;
  bool _settled = false; // coins paid and score saved
  bool _dailyDone = false;
  String _playerName = 'Joueur';
  List<TimeAttackBadge> _newBadges = const [];
  String? _banner;
  Timer? _bannerTimer;

  GameMode get _mode => widget.config.mode;
  bool get _isTimeAttack => _mode == GameMode.timeAttack;
  bool get _isDaily => _mode == GameMode.challenge;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    final scores = _scores;
    final prefs = await SharedPreferences.getInstance();
    final best = await scores.getBestScore(_mode);
    if (_isTimeAttack) await _badges.load();
    if (!mounted) return;
    setState(() {
      _best = best;
      _playerName = prefs.getString(PrefsKeys.playerName) ?? 'Joueur';
      _dailyDone = _isDaily &&
          prefs.getString(PrefsKeys.dailyChallengeDate) == _today() &&
          (prefs.getInt(PrefsKeys.dailyChallengeAttempts) ?? 0) >=
              GameConstants.dailyChallengeMaxAttempts;
    });
  }

  static String _today() {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)}';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _pause();
      _sound.pauseBackgroundMusic();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bannerTimer?.cancel();
    _ticker.dispose();
    _sound.stopBackgroundMusic();
    super.dispose();
  }

  // --- Run -----------------------------------------------------------------

  void _start() {
    if (_phase != _Phase.ready || _dailyDone) return;
    if (_isDaily) _countDailyAttempt();
    setState(() => _phase = _Phase.running);
    _sound.playBackgroundMusic();
    _run();
  }

  /// Counted at the start, so leaving the run does not give another try.
  Future<void> _countDailyAttempt() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _today();
    final used = prefs.getString(PrefsKeys.dailyChallengeDate) == today
        ? prefs.getInt(PrefsKeys.dailyChallengeAttempts) ?? 0
        : 0;
    await prefs.setString(PrefsKeys.dailyChallengeDate, today);
    await prefs.setInt(PrefsKeys.dailyChallengeAttempts, used + 1);
  }

  void _run() {
    _lastTick = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (_phase != _Phase.running) return;
    setState(() => _engine.update(dt));
    _engine.takeEvents().forEach(_onEvent);
  }

  void _onEvent(RunEvent event) {
    switch (event) {
      case RunEvent.jump:
        _sound.playJumpSound();
        HapticFeedback.lightImpact();
      case RunEvent.pickup:
        _sound.playCoinSound();
      case RunEvent.shieldBroken:
        _sound.playHitSound();
        HapticFeedback.mediumImpact();
      case RunEvent.levelUp:
        _showBanner('Niveau ${_engine.level}');
      case RunEvent.targetReached:
        _sound.playCoinSound();
        _showBanner('Objectif atteint !');
      case RunEvent.obstacleCleared:
        break;
      case RunEvent.crash:
        HapticFeedback.heavyImpact();
        _onRunEnded();
      case RunEvent.timeUp:
        _onRunEnded();
    }
  }

  void _showBanner(String text) {
    _bannerTimer?.cancel();
    setState(() => _banner = text);
    _bannerTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _banner = null);
    });
  }

  void _tap() {
    switch (_phase) {
      case _Phase.ready:
        _start();
      case _Phase.running:
        _engine.jump();
        _engine.takeEvents().forEach(_onEvent);
      case _Phase.paused:
      case _Phase.over:
        break;
    }
  }

  void _pause() {
    if (_phase != _Phase.running) return;
    _ticker.stop();
    _sound.pauseBackgroundMusic();
    setState(() => _phase = _Phase.paused);
  }

  void _resume() {
    if (_phase != _Phase.paused) return;
    setState(() => _phase = _Phase.running);
    _sound.resumeBackgroundMusic();
    _run();
  }

  Future<void> _useCharge(PowerUpType type) async {
    if (_phase != _Phase.running || _engine.isActive(type)) return;
    if (await _powerUps.consume(type) && mounted) {
      setState(() => _engine.activate(type));
      _sound.playCoinSound();
    }
  }

  // --- End of run ------------------------------------------------------------

  bool get _success => _engine.timeUp || _engine.targetReached;

  int get _reward {
    final coins = _engine.coins;
    if (!_isDaily) return coins < 1 ? 1 : coins;
    final bonus =
        _engine.targetReached ? GameConstants.dailyChallengeBonusCoins * 2 : 0;
    return (coins + GameConstants.dailyChallengeBonusCoins + bonus)
        .clamp(1, GameConstants.dailyChallengeMaxCoins + bonus);
  }

  Future<void> _onRunEnded() async {
    _ticker.stop();
    _sound.pauseBackgroundMusic();
    _sound.playGameOverSound();
    _bestBefore = _best;
    setState(() {
      _phase = _Phase.over;
      if (_engine.score > _best) _best = _engine.score;
    });
    if (_isTimeAttack && _engine.timeUp) {
      _segments++;
      await _evaluateBadges();
    } else {
      _newBadges = const [];
    }
    if (mounted) _showEndDialog();
  }

  Future<void> _evaluateBadges() async {
    _newBadges = await _badges.evaluateAndUnlock(
      segmentsCompleted: _segments,
      extensionsCount: _extensions,
      totalSurvivedSeconds: _engine.elapsed.floor(),
    );
  }

  /// Pays the coins and saves the score, once per run.
  Future<void> _settle() async {
    if (_settled) return;
    _settled = true;
    final shop = context.read<ShopService>();
    await shop.addCoins(_reward, source: _mode.name);
    await _scores.saveScore(
      mode: _mode,
      score: _engine.score,
      level: _engine.level,
      playerName: _playerName,
    );
  }

  Future<void> _rename(String name) async {
    _playerName = name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PrefsKeys.playerName, name);
  }

  void _showEndDialog() {
    final canExtend = _isTimeAttack && _engine.timeUp;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => PopScope(
        canPop: false,
        child: GameOverDialog(
          score: _engine.score,
          bestScore: _best,
          isNewBest: _engine.score > _bestBefore,
          level: _engine.level,
          mode: widget.title,
          playerName: _playerName,
          isSuccess: _success,
          coinsEarned: _reward,
          offerRevive: !_reviveUsed && !_isDaily && _engine.crashed,
          offerContinue: canExtend,
          extensionsCount: _extensions,
          totalSurvivedSeconds: _engine.elapsed.floor(),
          newBadges: _newBadges,
          unlockedBadges: _isTimeAttack ? _unlockedBadges : const [],
          canReplay: !_isDaily,
          onSaveScore: _rename,
          onRevive: () {
            Navigator.of(dialog).pop();
            _reviveUsed = true;
            _engine.revive();
            _continueRun();
          },
          onContinueViaAd: () => _extend(dialog, viaAd: true),
          onContinueViaCoins: () => _extend(dialog, viaAd: false),
          onReplay: () => _leaveDialog(dialog, replay: true),
          onMenu: () => _leaveDialog(dialog, replay: false),
        ),
      ),
    );
  }

  void _continueRun() {
    setState(() => _phase = _Phase.running);
    _sound.resumeBackgroundMusic();
    _run();
  }

  Future<void> _leaveDialog(BuildContext dialog, {required bool replay}) async {
    final ads = context.read<AdService>();
    await _settle();
    await ads.showInterstitialBetweenRuns();
    if (!mounted || !dialog.mounted) return;
    Navigator.of(dialog).pop();
    if (!replay) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _engine = RunEngine(widget.config);
      _phase = _Phase.ready;
      _extensions = 0;
      _segments = 0;
      _reviveUsed = false;
      _settled = false;
      _newBadges = const [];
      _banner = null;
    });
  }

  Future<void> _extend(BuildContext dialog, {required bool viaAd}) async {
    final ads = context.read<AdService>();
    final shop = context.read<ShopService>();
    final messenger = ScaffoldMessenger.of(context);
    void warn(String text) => messenger.showSnackBar(
          SnackBar(content: Text(text), backgroundColor: Colors.orange),
        );

    if (viaAd) {
      if (!ads.adsRemoved && !await ads.showRewardedAd()) {
        warn('Pub indisponible. Essaie avec des pièces.');
        return;
      }
    } else if (!await shop.spendCoins(
      GameConstants.timeAttackExtendCoinCost,
      reason: 'time_attack_extend',
    )) {
      warn('Pas assez de pièces.');
      return;
    }
    if (!mounted) return;
    _extensions++;
    await _evaluateBadges();
    unawaited(AnalyticsService.instance.logEvent(
      'time_attack_extend',
      parameters: {'via': viaAd ? 'ad' : 'coins', 'extensions': _extensions},
    ));
    if (!mounted || !dialog.mounted) return;
    Navigator.of(dialog).pop();
    _engine.extendTime(GameConstants.timeAttackExtensionSeconds);
    _continueRun();
  }

  // --- View --------------------------------------------------------------------

  List<TimeAttackBadge> get _unlockedBadges =>
      TimeAttackBadge.values.where(_badges.isUnlocked).toList();

  PowerUpType? get _shownPowerUp {
    for (final type in PowerUpType.values) {
      if (_engine.isActive(type)) return type;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    _engine.screenWidth = width;
    final shop = context.watch<ShopService>();
    final running = _phase == _Phase.running;

    return PopScope(
      // Back pauses a run instead of losing it.
      canPop: !running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pause();
      },
      child: Scaffold(
        backgroundColor: Colors.blueGrey[900],
        body: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              // On touch, not on release: jumping must feel immediate.
              onTapDown: (_) => _tap(),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  BackgroundParallax(
                    isNightMode: _engine.isNight,
                    customBackground: shop.selectedBackgroundAsset,
                    scrollOffset: _engine.scroll,
                    parallaxFactor: 0.5,
                  ),
                  ScrollingClouds(
                    speed: _engine.speed * 55,
                    isPaused: !running,
                    cloudCount: 5,
                  ),
                  for (final o in _engine.obstacles)
                    for (var i = 0; i < o.count; i++)
                      Positioned(
                        left: o.x * width - 30 + i * RunEngine.pairSpacing,
                        bottom: GamePositions.obstacleGroundLevel,
                        child: const ObstacleWidget(positionX: 0),
                      ),
                  for (final p in _engine.pickups)
                    Positioned(
                      left: p.x * width - 20,
                      bottom: GamePositions.powerUpGroundLevel,
                      child: SizedBox.square(
                        dimension: 40,
                        child: PowerUpWidget(
                          key: ObjectKey(p),
                          xPosition: 0,
                          powerUpType: p.type,
                          isAnimated: false,
                        ),
                      ),
                    ),
                  Positioned(
                    left: GamePositions.dinoLeftPosition,
                    bottom: GamePositions.dinoGroundLevel +
                        _engine.dinoY * GamePositions.dinoJumpMultiplier,
                    child: DinoWidget(
                      dinoY: _engine.dinoY,
                      isJumping: _engine.isJumping,
                      isHit: _engine.crashed,
                      runVelocity: (_engine.speed / widget.config.startSpeed)
                          .clamp(1.0, 3.0),
                      hasShield: _engine.hasShield,
                      hasInvincibility: _engine.isProtected,
                      activePowerUp: _shownPowerUp,
                      skinId: shop.selectedSkin,
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(child: _buildHud()),
            if (_banner != null && running) _buildBanner(),
            if (_phase == _Phase.ready) _buildReady(),
            if (_phase == _Phase.paused) _buildPause(),
          ],
        ),
      ),
    );
  }

  Widget _buildHud() {
    const shadow = [Shadow(blurRadius: 4, color: Colors.black)];
    final target = widget.config.target;
    final left = _engine.timeLeft;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.topLeft,
            child: IgnorePointer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    target == null
                        ? '${_engine.score}'
                        : '${_engine.score} / $target',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      shadows: shadow,
                    ),
                  ),
                  Text(
                    'Record $_best  ·  Niveau ${_engine.level}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.white,
                      shadows: shadow,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final type in PowerUpType.values)
                    if (_engine.isActive(type)) _effectChip(type),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.topRight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (_phase == _Phase.running)
                  IconButton.filled(
                    tooltip: 'Pause',
                    onPressed: _pause,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.pause),
                  ),
                if (left != null)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: left <= 10 ? Colors.red : Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${left.ceil()} s',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (widget.config.allowCharges && _phase == _Phase.running)
            Align(alignment: Alignment.bottomCenter, child: _buildCharges()),
        ],
      ),
    );
  }

  /// Power-ups bought in the shop: tap to use one.
  Widget _buildCharges() {
    final owned = context.watch<PowerUpService>().ownedPowerUps;
    return Wrap(
      spacing: 10,
      children: [
        for (final type in PowerUpType.values)
          if ((owned[type] ?? 0) > 0)
            Semantics(
              button: true,
              label: type.displayName,
              child: GestureDetector(
                onTap: () => _useCharge(type),
                child: Opacity(
                  opacity: _engine.isActive(type) ? 0.45 : 1,
                  child: Badge(
                    label: Text('${owned[type]}'),
                    backgroundColor: Colors.green.shade800,
                    child: Container(
                      width: 52,
                      height: 52,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white70, width: 2),
                      ),
                      child: Image.asset(type.iconPath),
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _effectChip(PowerUpType type) {
    final seconds = _engine.secondsLeft(type).ceil();
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        type == PowerUpType.shield
            ? type.displayName
            : '${type.displayName}  $seconds s',
        style: const TextStyle(color: Colors.white, fontSize: 13),
      ),
    );
  }

  Widget _buildBanner() => IgnorePointer(
        child: Align(
          alignment: const Alignment(0, -0.45),
          child: Text(
            _banner!,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: Colors.amber,
              shadows: [Shadow(blurRadius: 6, color: Colors.black)],
            ),
          ),
        ),
      );

  Widget _panel(List<Widget> children) => ColoredBox(
        color: Colors.black54,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      );

  static const _titleStyle = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.bold,
    color: Colors.white,
  );

  Widget _wideButton(String label, IconData icon, VoidCallback onPressed) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: FilledButton.icon(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.green.shade700,
            foregroundColor: Colors.white,
            minimumSize: const Size(220, 52),
          ),
          icon: Icon(icon),
          label: Text(label, style: const TextStyle(fontSize: 18)),
        ),
      );

  Widget _buildReady() => _panel([
        Text(widget.title, style: _titleStyle, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(
          widget.config.description,
          style: const TextStyle(fontSize: 16, color: Colors.white, height: 1.4),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        if (_dailyDone) ...[
          const Text(
            'Défi déjà tenté aujourd\'hui. Reviens demain !',
            style: TextStyle(fontSize: 16, color: Colors.amber),
            textAlign: TextAlign.center,
          ),
        ] else
          _wideButton('Jouer', Icons.play_arrow, _start),
        if (_isTimeAttack)
          TextButton.icon(
            onPressed: _showBadges,
            icon: const Icon(Icons.military_tech, color: Colors.amber),
            label: Text(
              'Badges ${_unlockedBadges.length}/${TimeAttackBadge.values.length}',
              style: const TextStyle(color: Colors.amber),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Menu', style: TextStyle(color: Colors.white)),
        ),
      ]);

  Widget _buildPause() => _panel([
        const Text('Pause', style: _titleStyle),
        _wideButton('Reprendre', Icons.play_arrow, _resume),
        TextButton(
          onPressed: () async {
            await _settle();
            if (mounted) Navigator.of(context).pop();
          },
          child: const Text(
            'Quitter la course',
            style: TextStyle(color: Colors.white),
          ),
        ),
      ]);

  void _showBadges() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Color(0xFF1A1A1A),
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final badge in TimeAttackBadge.values)
              ListTile(
                enabled: _badges.isUnlocked(badge),
                leading: Text(badge.emoji, style: const TextStyle(fontSize: 26)),
                title: Text(
                  badge.title,
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  badge.description,
                  style: const TextStyle(color: Colors.white70),
                ),
                trailing: Icon(
                  _badges.isUnlocked(badge)
                      ? Icons.check_circle
                      : Icons.lock_outline,
                  color: Colors.amber,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
