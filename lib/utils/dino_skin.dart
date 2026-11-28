import 'package:flutter/material.dart';

/// Visual identity for shop skins (tints until unique sprite sheets exist).
class DinoSkin {
  final String id;
  final ColorFilter? filter;
  final double opacity;

  const DinoSkin({
    required this.id,
    this.filter,
    this.opacity = 1.0,
  });

  static const classic = DinoSkin(id: 'dino_classic');

  static DinoSkin resolve(String? skinId) {
    switch (skinId) {
      case 'dino_golden':
        return DinoSkin(
          id: skinId!,
          filter: ColorFilter.mode(
            const Color(0xFFFFC107).withValues(alpha: 0.55),
            BlendMode.modulate,
          ),
        );
      case 'dino_neon':
        return DinoSkin(
          id: skinId!,
          filter: ColorFilter.mode(
            const Color(0xFF00E5FF).withValues(alpha: 0.65),
            BlendMode.modulate,
          ),
        );
      case 'dino_robot':
        return DinoSkin(
          id: skinId!,
          filter: ColorFilter.mode(
            const Color(0xFF90A4AE).withValues(alpha: 0.7),
            BlendMode.modulate,
          ),
        );
      case 'dino_ghost':
        return DinoSkin(
          id: skinId!,
          filter: ColorFilter.mode(
            const Color(0xFFB39DDB).withValues(alpha: 0.5),
            BlendMode.modulate,
          ),
          opacity: 0.75,
        );
      case 'dino_classic':
      default:
        return classic;
    }
  }

  /// Preview color for shop cards.
  static Color accentColor(String? skinId) {
    switch (skinId) {
      case 'dino_golden':
        return const Color(0xFFFFC107);
      case 'dino_neon':
        return const Color(0xFF00E5FF);
      case 'dino_robot':
        return const Color(0xFF90A4AE);
      case 'dino_ghost':
        return const Color(0xFFB39DDB);
      default:
        return const Color(0xFF4CAF50);
    }
  }
}
