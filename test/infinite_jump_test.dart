import 'dart:math';

import 'package:dino_game_v2/utils/collision_helper.dart';
import 'package:dino_game_v2/utils/game_constants.dart';
import 'package:flutter_test/flutter_test.dart';

/// Seconds the dino stays above [GameConstants.airborneClearance] in Infinite.
double _airtime() {
  const v = GameConstants.jumpForce;
  const g = GameConstants.infiniteGravity;
  const h = GameConstants.airborneClearance;
  final d = sqrt(v * v - 2 * g * h);
  return 2 * d / g; // t2 - t1 of v*t - g/2*t^2 = h
}

void main() {
  test('Infinite: a jump clears a cactus on every common screen width', () {
    for (final width in [320.0, 360.0, 393.0, 411.0, 600.0, 800.0]) {
      var normSpeed = GameConstants.infiniteInitialSpeed * 60; // per second
      if (width < GameConstants.referenceScreenWidth) {
        normSpeed *= GameConstants.referenceScreenWidth / width;
      }
      final travelledPx = normSpeed * width * _airtime();
      final neededPx = 2 *
          (CollisionHelper.dinoHalfWidth(width) +
              CollisionHelper.obstacleHalfWidth(width)) *
          width;
      // Keep a comfortable margin (~30px) so kids' timing isn't pixel-perfect.
      expect(travelledPx - neededPx, greaterThan(30),
          reason: 'width=$width travelled=$travelledPx needed=$neededPx');
    }
  });
}
