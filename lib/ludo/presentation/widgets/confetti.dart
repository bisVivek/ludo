import 'dart:math';

import 'package:flutter/material.dart';

import '../../domain/models/player_color.dart';
import 'ludo_colors.dart';

/// Full-screen confetti shower. Plays once each time [trigger] changes
/// (and is non-zero). Touches pass through it.
class ConfettiOverlay extends StatefulWidget {
  const ConfettiOverlay({super.key, required this.trigger, this.duration = const Duration(milliseconds: 2600)});

  final int trigger;
  final Duration duration;

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _Particle {
  _Particle(Random r)
    : x = r.nextDouble(),
      delay = r.nextDouble() * 0.25,
      speed = 0.6 + r.nextDouble() * 0.6,
      drift = (r.nextDouble() - 0.5) * 0.3,
      spin = (r.nextDouble() - 0.5) * 12,
      size = 6 + r.nextDouble() * 7,
      color = [...PlayerColor.values.map((c) => c.base), const Color(0xFFFFC53D), Colors.white][r.nextInt(6)],
      round = r.nextBool();

  final double x, delay, speed, drift, spin, size;
  final Color color;
  final bool round;
}

class _ConfettiOverlayState extends State<ConfettiOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: widget.duration);
  final _random = Random();
  List<_Particle> _particles = const [];

  @override
  void initState() {
    super.initState();
    if (widget.trigger != 0) _play();
  }

  @override
  void didUpdateWidget(ConfettiOverlay old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger && widget.trigger != 0) _play();
  }

  void _play() {
    _particles = List.generate(90, (_) => _Particle(_random));
    _a.forward(from: 0);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _a,
          builder: (context, _) => _a.isAnimating
              ? CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_particles, _a.value))
              : const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.particles, this.t);
  final List<_Particle> particles;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final y = -0.05 + local * p.speed * 1.25;
      final x = p.x + p.drift * local + sin(local * 10 + p.x * 6) * 0.02;
      final fade = local > 0.8 ? (1 - local) / 0.2 : 1.0;
      final paint = Paint()..color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(x * size.width, y * size.height);
      canvas.rotate(p.spin * local);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size * 0.4, paint);
      } else {
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.45), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
