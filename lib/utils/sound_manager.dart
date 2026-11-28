import 'package:flutter/foundation.dart';
import '../services/sound_service.dart';
import '../models/sound_type.dart';

/// Thin facade so existing mode code keeps calling `SoundManager()`
/// while settings + playback go through the app-level [SoundService].
class SoundManager {
  static final SoundManager _instance = SoundManager._internal();
  factory SoundManager() => _instance;
  SoundManager._internal();

  final SoundService _sound = SoundService();

  bool get isMusicOn => _sound.musicEnabled;
  bool get areEffectsOn => _sound.soundEffectsEnabled;
  double get musicVolume => _sound.musicVolume;
  double get effectsVolume => _sound.soundEffectsVolume;

  set isMusicOn(bool value) => _sound.setMusicEnabled(value);
  set areEffectsOn(bool value) => _sound.setSoundEffectsEnabled(value);

  Future<void> initialize() => _sound.initialize();

  Future<void> playBackgroundMusic() => _sound.playBackgroundMusic();

  Future<void> pauseBackgroundMusic() => _sound.pauseBackgroundMusic();

  Future<void> resumeBackgroundMusic() => _sound.resumeBackgroundMusic();

  Future<void> stopBackgroundMusic() => _sound.stopBackgroundMusic();

  Future<void> setMusicVolume(double volume) => _sound.setMusicVolume(volume);

  void setEffectsVolume(double volume) {
    _sound.setSoundEffectsVolume(volume);
  }

  Future<void> toggleMusic(bool isOn) => _sound.toggleMusic(isOn);

  void toggleEffects(bool isOn) => _sound.toggleEffects(isOn);

  Future<void> playEffect(String fileName) => _sound.playEffect(fileName);

  Future<void> playJumpSound() => _sound.playSoundEffect(SoundType.jump);

  Future<void> playCrashSound() =>
      _sound.playSoundEffect(SoundType.collision);

  Future<void> playGameOverSound() =>
      _sound.playSoundEffect(SoundType.gameover);

  Future<void> playScoreSound() => _sound.playSoundEffect(SoundType.coin);

  Future<void> playCoinSound() => _sound.playSoundEffect(SoundType.coin);

  Future<void> playHitSound() => _sound.playSoundEffect(SoundType.collision);

  /// Do NOT tear down the shared [SoundService] from a single screen.
  Future<void> dispose() async {
    await stopBackgroundMusic();
    if (kDebugMode) print('🔇 SoundManager: BGM stopped (service kept alive)');
  }
}
