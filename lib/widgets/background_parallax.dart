import 'package:flutter/material.dart';

/// Fond qui défile en boucle (2 tuiles) pour donner l'impression de course.
class BackgroundParallax extends StatelessWidget {
  final bool isNightMode;
  final String? customBackground;

  /// Distance parcourue (unités monde) — augmente pendant la course.
  final double scrollOffset;

  /// 0.2 = ciel lent, 1.0 = sol rapide.
  final double parallaxFactor;

  const BackgroundParallax({
    super.key,
    this.isNightMode = false,
    this.customBackground,
    this.scrollOffset = 0,
    this.parallaxFactor = 0.55,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = size.width;
    final h = size.height;
    final asset = customBackground ?? 'assets/images/background.png';

    // Défilement vers la gauche, boucle sans à-coup
    final travelled = scrollOffset * parallaxFactor;
    final index = travelled.floor();
    final left = -(travelled - index) * w;

    // Une tuile sur deux est retournée : les bords se prolongent, sans la
    // coupure nette visible quand la même image se répète.
    Widget tile(double x, int number) {
      return Positioned(
        left: x,
        top: 0,
        width: w + 2, // +2 évite le filet entre tuiles
        height: h,
        child: Transform.flip(
          flipX: number.isOdd,
          child: Image.asset(
            asset,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.low,
            gaplessPlayback: true,
            color: isNightMode ? Colors.indigo[900] : null,
            colorBlendMode: isNightMode ? BlendMode.softLight : null,
          ),
        ),
      );
    }

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors:
                    isNightMode
                        ? [Colors.indigo[900]!, Colors.black]
                        : [Colors.lightBlue[300]!, Colors.lightBlue[100]!],
              ),
            ),
          ),
          tile(left, index),
          tile(left + w, index + 1),
          // Léger voile bas pour ancrer le sol
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 90,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: isNightMode ? 0.35 : 0.12),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
