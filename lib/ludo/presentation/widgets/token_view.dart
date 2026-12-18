import 'dart:math';

import 'package:flutter/material.dart';

import '../../domain/models/player_color.dart';
import 'ludo_colors.dart';

/// A glossy, top-down game piece for the flat (2D) board.
class TokenPainter extends CustomPainter {
  const TokenPainter(this.color);

  final PlayerColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final centre = Offset(s / 2, s * 0.46);
    final r = s * 0.42;

    canvas.drawOval(
      Rect.fromCenter(center: Offset(s / 2, s * 0.84), width: s * 0.78, height: s * 0.24),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.32)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.04),
    );
    canvas.drawCircle(centre + Offset(0, s * 0.07), r, Paint()..color = color.dark);
    canvas.drawCircle(centre, r, Paint()..color = Colors.white);
    final cap = Rect.fromCircle(center: centre, radius: r * 0.78);
    canvas.drawCircle(
      centre,
      r * 0.78,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          colors: [color.light, color.base, color.dark],
          stops: const [0, 0.55, 1],
        ).createShader(cap),
    );
    canvas.drawCircle(
      centre,
      r * 0.42,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.1
        ..color = Colors.white.withValues(alpha: 0.55),
    );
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
  }

  @override
  bool shouldRepaint(TokenPainter old) => old.color != color;
}

/// A classic standing pawn (side view) for the tilted 3D board: round base,
/// tapered body, collar and a glossy head. Drawn in a box 1 wide × 1.5 tall.
class PawnPainter extends CustomPainter {
  const PawnPainter(this.color);

  final PlayerColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final cx = w / 2;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.035
      ..strokeJoin = StrokeJoin.round
      ..color = color.dark;
    Shader bodyShader(Rect r) =>
        LinearGradient(colors: [color.light, color.base, color.dark], stops: const [0.05, 0.5, 1]).createShader(r);

    // Base disc.
    final baseRect = Rect.fromCenter(center: Offset(cx, h * 0.86), width: w * 0.9, height: h * 0.16);
    canvas.drawOval(baseRect.shift(Offset(0, h * 0.025)), Paint()..color = color.dark);
    canvas.drawOval(baseRect, Paint()..shader = bodyShader(baseRect));
    canvas.drawOval(baseRect, outline);

    // Body: a curved cone from the base up to the neck.
    final body = Path()
      ..moveTo(cx - w * 0.36, h * 0.85)
      ..quadraticBezierTo(cx - w * 0.2, h * 0.62, cx - w * 0.12, h * 0.42)
      ..lineTo(cx + w * 0.12, h * 0.42)
      ..quadraticBezierTo(cx + w * 0.2, h * 0.62, cx + w * 0.36, h * 0.85)
      ..close();
    canvas.drawPath(body, Paint()..shader = bodyShader(body.getBounds()));
    canvas.drawPath(body, outline);

    // Collar.
    final collar = Rect.fromCenter(center: Offset(cx, h * 0.42), width: w * 0.46, height: h * 0.08);
    canvas.drawOval(collar, Paint()..shader = bodyShader(collar));
    canvas.drawOval(collar, outline);

    // Head.
    final headC = Offset(cx, h * 0.26);
    final headR = w * 0.25;
    canvas.drawCircle(
      headC,
      headR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.45),
          colors: [Colors.white.withValues(alpha: 0.95), color.light, color.base, color.dark],
          stops: const [0, 0.25, 0.6, 1],
        ).createShader(Rect.fromCircle(center: headC, radius: headR)),
    );
    canvas.drawCircle(headC, headR, outline);

    // Highlight streak down the body.
    canvas.drawLine(
      Offset(cx - w * 0.1, h * 0.5),
      Offset(cx - w * 0.2, h * 0.78),
      Paint()
        ..strokeWidth = w * 0.05
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.45),
    );
  }

  @override
  bool shouldRepaint(PawnPainter old) => old.color != color;
}

/// One token on the board, with hop animation and a "tap me" highlight.
///
/// When [standing] is true the token is drawn as an upright pawn (for the
/// 3D board); its box is then [size] wide and 1.5 × [size] tall.
class TokenView extends StatelessWidget {
  const TokenView({
    super.key,
    required this.color,
    required this.size,
    required this.hop,
    required this.hopDuration,
    this.standing = false,
    this.highlight,
  });

  final PlayerColor color;
  final double size;
  final bool standing;

  /// Increments on every step; restarts the hop arc.
  final int hop;
  final Duration hopDuration;

  /// Pulse animation (0..1) while the token can be moved, else null.
  final Animation<double>? highlight;

  @override
  Widget build(BuildContext context) {
    final box = Size(size, standing ? size * 1.5 : size);
    Widget piece = CustomPaint(size: box, painter: standing ? PawnPainter(color) : TokenPainter(color));

    final pulse = highlight;
    if (pulse != null) {
      piece = AnimatedBuilder(
        animation: pulse,
        child: piece,
        builder: (context, child) {
          final t = pulse.value;
          if (standing) {
            // The ring is drawn flat on the board by the board view; the pawn bobs.
            return Transform.translate(offset: Offset(0, -size * 0.18 * t), child: child);
          }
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

    return Semantics(
      label: '${color.label} token${highlight != null ? ', movable' : ''}',
      child: TweenAnimationBuilder<double>(
        key: ValueKey(hop),
        tween: Tween(begin: hop == 0 ? 1.0 : 0.0, end: 1.0),
        duration: hopDuration,
        curve: Curves.easeOut,
        child: piece,
        builder: (context, t, child) {
          final arc = sin(pi * t);
          return Transform.translate(
            offset: Offset(0, -size * (standing ? 0.45 : 0.32) * arc),
            child: Transform.scale(scale: 1 + 0.12 * arc, child: child),
          );
        },
      ),
    );
  }
}
