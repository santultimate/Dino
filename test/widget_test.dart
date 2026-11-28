import 'package:dino_game_v2/models/game_mode.dart';
import 'package:dino_game_v2/utils/difficulty_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DifficultyManager', () {
    test('speed grows with level and stays bounded', () {
      for (final mode in GameMode.values) {
        final low = DifficultyManager.getCurrentSpeed(1, mode);
        final high = DifficultyManager.getCurrentSpeed(50, mode);
        expect(high, greaterThanOrEqualTo(low), reason: '$mode');
        expect(high, lessThanOrEqualTo(0.02), reason: '$mode');
      }
    });
  });
}
