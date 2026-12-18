import 'dart:math';

import 'package:flutter/material.dart';

import '../../domain/models/player_color.dart';
import 'ludo_colors.dart';

/// A glossy, top-down game piece: soft shadow, white rim, domed colour cap.
class TokenPainter extends CustomPainter {
  const TokenPainter(this.color, {this.dimmed = false});

  final PlayerColor color;
  final bool dimmed;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final centre = Offset(s / 2, s * 0.46);
    final r = s * 0.42;

    // Contact shadow.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(s / 2, s * 0.84), width: s * 0.78, height: s * 0.24),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.32)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.04),
    );
    // Side wall (gives the piece height).
    canvas.drawCircle(centre + Offset(0, s * 0.07), r, Paint()..color = color.dark);
    // Rim.
    canvas.drawCircle(centre, r, Paint()..color = Colors.white);
    // Cap.
    final cap = Rect.fromCircle(center: centre, radius: r * 0.78);
    canvas.drawCircle(
      centre,
      r * 0.78,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.0,
          colors: [color.light, color.base, color.dark],
          stops: const [0, 0.55, 1],
        ).createShader(cap),
    );
    // Inner ring.
    canvas.drawCircle(
      centre,
      r * 0.42,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.1
        ..color = Colors.white.withValues(alpha: 0.55),
    );
    // Specular highlight.
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: r * 0.6),
      pi * 1.1,
      pi * 0.45,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * 0.14
        ..color = Colors.white.withValues(alpha: 0.75),
    );
    if (dimmed) {
      canvas.drawCircle(centre, r, Paint()..color = Colors.black.withValues(alpha: 0.18));
    }
  }

  @override
  bool shouldRepaint(TokenPainter old) => old.color != color || old.dimmed != dimmed;
}

/// One token on the board, with hop animation and a "tap me" highlight.
class TokenView extends StatelessWidget {
  const TokenView({
    super.key,
    required this.color,
    required this.size,
    required this.hop,
    required this.hopDuration,
    this.highlight,
    this.onTap,
  });

  final PlayerColor color;
  final double size;

  /// Increments on every step; restarts the hop arc.
  final int hop;
  final Duration hopDuration;

  /// Pulse animation (0..1) while the token can be moved, else null.
  final Animation<double>? highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget piece = CustomPaint(size: Size.square(size), painter: TokenPainter(color));

    final pulse = highlight;
    if (pulse != null) {
      piece = AnimatedBuilder(
        animation: pulse,
        child: piece,
        builder: (context, child) {
          final t = pulse.value;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: Offset(0, size * 0.04),
                child: Container(
                  width: size * (1.0 + 0.18 * t),
                  height: size * (1.0 + 0.18 * t),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.95 - 0.5 * t),
                      width: size * 0.07,
                    ),
                    boxShadow: [BoxShadow(color: color.light.withValues(alpha: 0.8), blurRadius: size * 0.3)],
                  ),
                ),
              ),
              Transform.translate(offset: Offset(0, -size * 0.1 * t), child: child),
            ],
          );
        },
      );
    }

    piece = TweenAnimationBuilder<double>(
      key: ValueKey(hop),
      tween: Tween(begin: hop == 0 ? 1.0 : 0.0, end: 1.0),
      duration: hopDuration,
      curve: Curves.easeOut,
      child: piece,
      builder: (context, t, child) {
        final arc = sin(pi * t);
        return Transform.translate(
          offset: Offset(0, -size * 0.32 * arc),
          child: Transform.scale(scale: 1 + 0.12 * arc, child: child),
        );
      },
    );

    return Semantics(
      label: '${color.label} token${onTap != null ? ', movable' : ''}',
      button: onTap != null,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: piece),
    );
  }
}
