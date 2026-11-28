import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/game_state.dart';
import '../models/game_mode.dart';
import '../models/obstacle_type.dart';
import '../utils/game_constants.dart';
import '../utils/collision_helper.dart';

class GameService with ChangeNotifier {
  GameState _state = GameState.ready;
  double _dinoPosition = 0.0; // 0 = ground, positive = airborne
  double _obstaclePosition = 1.35;
  bool _isJumping = false;
  bool _isHit = false;
  int _score = 0;
  int _level = 1;
  double _speed = 0.007;
  double _jumpVelocity = 0;
  double _landscapeScroll = 0;
  double _screenWidth = 400;
  int _remainingTime = 60;
  ObstacleType _currentObstacle = ObstacleType.cactus;
  GameMode _currentMode = GameMode.infinite;
  bool _isGameOverHandled = false;
  final Random _random = Random();

  Timer? _gameTimer;
  Timer? _countdownTimer;

  GameState get state => _state;
  double get dinoPosition => _dinoPosition;
  double get obstaclePosition => _obstaclePosition;
  bool get isJumping => _isJumping;
  bool get isHit => _isHit;
  int get currentScore => _score;
  int get level => _level;
  int get remainingTime => _remainingTime;
  ObstacleType get currentObstacle => _currentObstacle;
  GameMode get currentMode => _currentMode;
  double get landscapeScroll => _landscapeScroll;
  double get speed => _speed;

  void updateScreenWidth(double width) {
    if (width > 0) _screenWidth = width;
  }

  Future<void> initialize({required GameMode mode}) async {
    _currentMode = mode;
    _resetGame();
    _currentObstacle = _randomObstacle();
  }

  void start() {
    if (_state != GameState.ready) return;

    _state = GameState.playing;
    _startGameLoop();

    if (_currentMode == GameMode.timeAttack) {
      _startCountdown();
    }

    notifyListeners();
  }

  void jump() {
    if (_state != GameState.playing) return;
    if (_isJumping || _dinoPosition > 0.02) return;

    _isJumping = true;
    _jumpVelocity = GameConstants.jumpForce;
    notifyListeners();
  }

  void togglePause() {
    if (_state == GameState.playing) {
      _pauseGame();
    } else if (_state == GameState.paused) {
      _resumeGame();
    }
    notifyListeners();
  }

  Future<void> reset() async {
    _resetGame();
    notifyListeners();
  }

  void _startGameLoop() {
    _gameTimer?.cancel();
    _gameTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (_state != GameState.playing || _isGameOverHandled) {
        timer.cancel();
        return;
      }

      // Jump physics
      if (_isJumping || _dinoPosition > 0) {
        _jumpVelocity -= GameConstants.gravity * 0.016;
        _dinoPosition += _jumpVelocity * 0.016;
        if (_dinoPosition <= 0) {
          _dinoPosition = 0;
          _jumpVelocity = 0;
          _isJumping = false;
        }
      }

      _obstaclePosition -= _speed;
      _landscapeScroll += _speed;

      if (_checkCollision()) {
        timer.cancel();
        _endGame();
        return;
      }

      if (_obstaclePosition < -0.35) {
        _onObstaclePassed();
      }

      // Soft distance points so the HUD never looks "stuck"
      // (obstacle clears remain the main score for challenges)
      notifyListeners();
    });
  }

  void _onObstaclePassed() {
    _score++;
    _currentObstacle = _randomObstacle();

    final shrink = (_level - 1) * 0.02;
    final minGap = (1.4 - shrink).clamp(1.1, 1.4);
    final maxGap = (2.1 - shrink * 0.4).clamp(minGap + 0.35, 2.1);
    final gap = minGap + _random.nextDouble() * (maxGap - minGap);
    _obstaclePosition = 1.35 + gap;

    if (_score % 5 == 0) {
      _level++;
      _speed = (_speed + 0.0004).clamp(0.007, 0.018);
    }
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_state != GameState.playing) {
        timer.cancel();
        return;
      }

      _remainingTime--;
      if (_remainingTime <= 0) {
        _endGame();
      }
      notifyListeners();
    });
  }

  bool _checkCollision() {
    return CollisionHelper.hitsObstacle(
      obstacleX: _obstaclePosition,
      dinoY: _dinoPosition,
      screenWidth: _screenWidth,
    );
  }

  ObstacleType _randomObstacle() {
    return ObstacleType.values[_random.nextInt(ObstacleType.values.length)];
  }

  void _pauseGame() {
    _state = GameState.paused;
    _gameTimer?.cancel();
    _countdownTimer?.cancel();
  }

  void _resumeGame() {
    _state = GameState.playing;
    _startGameLoop();
    if (_currentMode == GameMode.timeAttack) {
      _startCountdown();
    }
  }

  void _endGame() {
    gameOver();
  }

  void _resetGame() {
    _pauseGame();

    _state = GameState.ready;
    _dinoPosition = 0.0;
    _obstaclePosition = 1.5;
    _isJumping = false;
    _isHit = false;
    _jumpVelocity = 0;
    _landscapeScroll = 0;
    _score = 0;
    _level = 1;
    _speed = 0.007;
    _remainingTime = 60;
    _currentObstacle = ObstacleType.cactus;
    _isGameOverHandled = false;
  }

  void gameOver() {
    if (_isGameOverHandled) return;
    _isGameOverHandled = true;

    _isHit = true;
    _isJumping = false;
    _gameTimer?.cancel();
    _countdownTimer?.cancel();
    _state = GameState.gameOver;
    notifyListeners();
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }
}
