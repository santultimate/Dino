import 'dart:math';

import 'package:dino_game_v2/game/run_config.dart';
import 'package:dino_game_v2/game/run_engine.dart';
import 'package:dino_game_v2/models/power_up_type.dart';
import 'package:dino_game_v2/utils/collision_helper.dart';
import 'package:dino_game_v2/utils/game_constants.dart';
import 'package:flutter_test/flutter_test.dart';

/// Jumps so that the middle of the jump is above the middle of the cactus.
void autopilot(RunEngine e) {
  final dino = CollisionHelper.dinoCenterX(e.screenWidth);
  final ahead = e.obstacles.where((o) => o.x > dino).toList();
  if (ahead.isEmpty || e.isJumping) return;
  final o = ahead.first;
  final centre = o.x + (o.count - 1) * RunEngine.pairSpacing / 2 / e.screenWidth;
  final half = GameConstants.jumpForce / e.config.gravity;
  if (centre - dino <= e.widthsPerSecond * half) e.jump();
}

void main() {
  final configs = {
    'infinite': RunConfig.infinite,
    'timed': RunConfig.timeAttack,
    'hardcore': RunConfig.hardcore,
    for (var d = 1; d <= 20; d++)
      'daily $d': RunConfig.daily(DateTime(2027, 1, d)),
  };

  for (final width in [320.0, 360.0, 411.0, 800.0]) {
    for (final fps in [30, 60, 120]) {
      test('every mode is survivable at ${width.round()} dp, $fps fps', () {
        configs.forEach((name, config) {
          final e = RunEngine(config, random: Random(7), screenWidth: width);
          for (var i = 0; i < fps * 180 && !e.isOver; i++) {
            autopilot(e);
            e.update(1 / fps);
          }
          expect(e.crashed, isFalse,
              reason: '$name crashed after ${e.obstaclesCleared}');
          if (config.target != null) {
            expect(e.targetReached, isTrue,
                reason: '$name: ${e.obstaclesCleared}/${config.target}');
          }
        });
      });
    }
  }

  test('doing nothing ends the run, and a revive continues it', () {
    final e = RunEngine(RunConfig.infinite, random: Random(1));
    while (!e.crashed) {
      e.update(1 / 60);
    }
    final score = e.score;
    e.revive();
    expect(e.isOver, isFalse);
    expect(e.obstacles, isEmpty);
    e.update(1 / 60);
    expect(e.score, greaterThanOrEqualTo(score));
  });

  test('a tap just before landing jumps again on landing', () {
    final e = RunEngine(RunConfig.infinite, random: Random(1));
    e.jump();
    do {
      e.update(1 / 60);
    } while (!(e.velocity < 0 && e.dinoY < 0.35));
    e.jump();
    for (var i = 0; i < 12; i++) {
      e.update(1 / 60);
    }
    expect(e.velocity, greaterThan(0));
  });

  test('double jump only works while the power-up is active', () {
    final e = RunEngine(RunConfig.infinite, random: Random(1));
    void midAirTap() {
      e.jump();
      for (var i = 0; i < 20; i++) {
        e.update(1 / 60);
      }
      e.jump();
    }

    midAirTap();
    expect(e.takeEvents().where((x) => x == RunEvent.jump).length, 1);
    while (e.isJumping) {
      e.update(1 / 60);
    }
    e.activate(PowerUpType.speedBoost);
    midAirTap();
    expect(e.takeEvents().where((x) => x == RunEvent.jump).length, 2);
  });

  test('the shield absorbs one crash', () {
    final e = RunEngine(RunConfig.infinite, random: Random(1))
      ..activate(PowerUpType.shield);
    while (e.hasShield) {
      e.update(1 / 60);
    }
    expect(e.crashed, isFalse);
    while (!e.crashed) {
      e.update(1 / 60);
    }
    expect(e.obstaclesCleared, greaterThanOrEqualTo(1));
  });

  test('the clock ends a timed run and can be extended', () {
    final e = RunEngine(RunConfig.timeAttack, random: Random(3));
    while (!e.isOver) {
      autopilot(e);
      e.update(1 / 60);
    }
    expect(e.timeUp, isTrue);
    e.extendTime(30);
    expect(e.isOver, isFalse);
    expect(e.timeLeft, 30);
  });

  test('double coins pays twice', () {
    int run(bool doubled) {
      final e = RunEngine(RunConfig.hardcore, random: Random(5));
      if (doubled) e.activate(PowerUpType.doubleCoins);
      while (e.obstaclesCleared < 4) {
        autopilot(e);
        e.update(1 / 60);
      }
      return e.coins;
    }

    expect(run(true), 2 * run(false));
  });
}
