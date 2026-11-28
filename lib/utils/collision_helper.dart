import 'game_constants.dart';

/// Collision unifiée : coords normalisées (0..1) alignées sur le rendu
/// (`left: x * screenWidth - 30` pour obstacles 60px → centre à `x`).
class CollisionHelper {
  CollisionHelper._();

  /// Centre horizontal du dino (normalisé), cohérent avec [GamePositions.dinoLeftPosition].
  static double dinoCenterX(double screenWidth) {
    // DinoWidget ~80px de large, ancré à left=80
    const dinoWidthPx = 80.0;
    return (GamePositions.dinoLeftPosition + dinoWidthPx * 0.45) / screenWidth;
  }

  /// Hitbox horizontale du dino (demi-largeur normalisée), un peu plus étroite
  /// que le sprite pour rester fair.
  static double dinoHalfWidth(double screenWidth) {
    return (32.0 / screenWidth).clamp(0.05, 0.10);
  }

  /// Hitbox cactus (demi-largeur), resserrée sur le tronc.
  static double obstacleHalfWidth(double screenWidth) {
    return (22.0 / screenWidth).clamp(0.035, 0.08);
  }

  static bool isAirborne(double dinoY) =>
      dinoY >= GameConstants.airborneClearance;

  /// Collision obstacle ↔ dino (sol uniquement).
  static bool hitsObstacle({
    required double obstacleX,
    required double dinoY,
    required double screenWidth,
  }) {
    if (isAirborne(dinoY)) return false;
    final dinoX = dinoCenterX(screenWidth);
    final reach =
        dinoHalfWidth(screenWidth) + obstacleHalfWidth(screenWidth);
    return (obstacleX - dinoX).abs() < reach;
  }

  /// Ramassage power-up (un peu plus généreux, aussi en l'air bas).
  static bool hitsPowerUp({
    required double powerUpX,
    required double dinoY,
    required double screenWidth,
  }) {
    if (dinoY > 0.55) return false; // trop haut
    final dinoX = dinoCenterX(screenWidth);
    final reach = dinoHalfWidth(screenWidth) + 0.08;
    return (powerUpX - dinoX).abs() < reach;
  }
}
