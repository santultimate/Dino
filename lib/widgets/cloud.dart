import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Nuage décoratif (sans Positioned — le parent Stack le positionne).
class CloudWidget extends StatelessWidget {
  final double size;
  final double speed;
  final double initialX;
  final double y;

  const CloudWidget({
    super.key,
    this.size = 60.0,
    this.speed = 1.0,
    this.initialX = 0,
    this.y = 50,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.6,
      child: CustomPaint(
        painter: _CloudPainter(color: Colors.white.withValues(alpha: 0.85)),
      ),
    );
  }
}

class _CloudPainter extends CustomPainter {
  final Color color;
  _CloudPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawOval(
      Rect.fromLTWH(
        size.width * 0.1,
        size.height * 0.35,
        size.width * 0.8,
        size.height * 0.5,
      ),
      paint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.3, size.height * 0.4),
      size.height * 0.35,
      paint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.55, size.height * 0.3),
      size.height * 0.4,
      paint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.75, size.height * 0.45),
      size.height * 0.3,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CloudPainter oldDelegate) =>
      oldDelegate.color != color;
}

class ScrollingClouds extends StatefulWidget {
  final double speed;
  final bool isPaused;
  final int cloudCount;

  const ScrollingClouds({
    super.key,
    this.speed = 1.0,
    this.isPaused = false,
    this.cloudCount = 5,
  });

  @override
  State<ScrollingClouds> createState() => _ScrollingCloudsState();
}

class _ScrollingCloudsState extends State<ScrollingClouds>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final List<double> _positions = [];
  final List<double> _speeds = [];
  final List<double> _tops = [];
  final List<double> _sizes = [];
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < widget.cloudCount; i++) {
      _positions.add(0.2 + i * 0.55);
      _speeds.add(0.015 + i * 0.004);
      _tops.add(40.0 + i * 28.0);
      _sizes.add(48.0 + (i % 3) * 10.0);
    }
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (widget.isPaused) {
      _last = elapsed;
      return;
    }
    final dt = _last == Duration.zero
        ? 1 / 60
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final clamped = dt.clamp(0.0, 0.05);
    if (clamped <= 0) return;

    setState(() {
      for (var i = 0; i < _positions.length; i++) {
        _positions[i] -= _speeds[i] * widget.speed * clamped * 60 * 0.01;
        if (_positions[i] < -0.25) {
          _positions[i] = 1.2 + (i * 0.05);
        }
      }
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return IgnorePointer(
      child: Stack(
        children: [
          for (var i = 0; i < _positions.length; i++)
            Positioned(
              left: _positions[i] * width,
              top: _tops[i],
              child: CloudWidget(size: _sizes[i]),
            ),
        ],
      ),
    );
  }
}
