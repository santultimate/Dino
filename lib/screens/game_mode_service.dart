import 'package:flutter/material.dart';

import '../game/run_config.dart';
import '../models/game_mode.dart';
import 'run_screen.dart';

/// Builds the game screen of each mode.
class GameModeService with ChangeNotifier {
  static String title(GameMode mode) {
    switch (mode) {
      case GameMode.infinite:
        return 'Mode Infini';
      case GameMode.timeAttack:
        return 'Contre la montre';
      case GameMode.challenge:
        return 'Défi quotidien';
      case GameMode.hardcore:
        return 'Mode Hardcore';
    }
  }

  Widget screenFor(GameMode mode) {
    final config = switch (mode) {
      GameMode.infinite => RunConfig.infinite,
      GameMode.timeAttack => RunConfig.timeAttack,
      GameMode.hardcore => RunConfig.hardcore,
      GameMode.challenge => RunConfig.daily(DateTime.now()),
    };
    return RunScreen(config: config, title: title(mode));
  }
}
