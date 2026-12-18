import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../domain/models/ludo_rules.dart';
import '../../domain/models/player_color.dart';
import 'ludo_colors.dart';

/// Paints the static board. Only red's quarter is described; each colour's
/// quarter is the same drawing rotated about the centre, matching the
/// domain's [BoardLayout]. Wrapped in a RepaintBoundary by the board view so
/// it is rasterised once and never repainted during play.
class BoardPainter extends CustomPainter {
  const BoardPainter({required this.rules, required this.activeColors, this.quarterTurns = 0});

  final LudoRules rules;

  /// Clockwise quarter turns of the whole drawing, so the viewer's colour
  /// sits bottom-right. Must match the turns used to place the tokens.
  final int quarterTurns;

  /// Colours in the game; unused yards are drawn muted.
  final Set<PlayerColor> activeColors;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 15;
    final board = Offset.zero & size;
    final radius = Radius.circular(c * 0.6);

    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(board, radius));
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(quarterTurns * pi / 2);
    canvas.translate(-size.width / 2, -size.height / 2);
    canvas.drawRect(board, Paint()..color = AppColors.boardBase);

    for (final color in PlayerColor.values) {
      canvas.save();
      canvas.translate(size.width / 2, size.height / 2);
      canvas.rotate(color.index * pi / 2);
      canvas.translate(-size.width / 2, -size.height / 2);
      _paintQuarter(canvas, c, color);
      canvas.restore();
    }
    _paintCentre(canvas, c);
    canvas.restore();

    // Outer frame.
    canvas.drawRRect(
      RRect.fromRectAndRadius(board.deflate(c * 0.06), radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = c * 0.12
        ..color = const Color(0xFFE9E1CF),
    );
  }

  Rect _cell(double c, num col, num row) => Rect.fromLTWH(col * c, row * c, c, c);

  void _paintQuarter(Canvas canvas, double c, PlayerColor color) {
    final active = activeColors.contains(color);
    final base = active ? color.base : Color.lerp(color.base, Colors.grey, 0.55)!;
    final light = active ? color.light : Color.lerp(color.light, Colors.grey, 0.55)!;

    // Yard: coloured 6×6 corner with a white inner court and four spots.
    final yard = Rect.fromLTWH(0, 0, c * 6, c * 6);
    canvas.drawRect(
      yard,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, base],
        ).createShader(yard),
    );
    final court = RRect.fromRectAndRadius(Rect.fromLTWH(c * 0.9, c * 0.9, c * 4.2, c * 4.2), Radius.circular(c * 0.7));
    canvas.drawRRect(court.shift(Offset(0, c * 0.08)), Paint()..color = Colors.black.withValues(alpha: 0.12));
    canvas.drawRRect(court, Paint()..color = Colors.white);
    final spotFill = Paint()..color = active ? color.tint : const Color(0xFFEDEDED);
    final spotRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = c * 0.09
      ..color = base.withValues(alpha: 0.7);
    for (final o in const [Offset(2, 2), Offset(4, 2), Offset(2, 4), Offset(4, 4)]) {
      final centre = o * c;
      canvas.drawCircle(centre, c * 0.62, spotFill);
      canvas.drawCircle(centre, c * 0.62, spotRing);
    }

    // Left arm (cols 0–5, rows 6–8): track, start square, home column.
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1, c * 0.035)
      ..color = AppColors.boardLine;
    for (var col = 0; col < 6; col++) {
      for (var row = 6; row <= 8; row++) {
        final rect = _cell(c, col, row);
        final isHomeColumn = row == 7 && col >= 1;
        final isStart = row == 6 && col == 1;
        if (isHomeColumn || isStart) {
          canvas.drawRect(
            rect,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [light, base],
              ).createShader(rect),
          );
        }
        canvas.drawRect(rect, line);
      }
    }

    // Start square: arrow pointing along the direction of travel (→).
    _paintArrow(canvas, _cell(c, 1, 6).center, c * 0.3, 0, Colors.white);

    // Star (safe) square in this arm.
    if (rules.safeStarSquares) {
      _paintStar(canvas, _cell(c, 2, 8).center, c * 0.36, const Color(0xFFB9B09C));
    }
    if (!rules.safeStartSquares) {
      // Start squares are not safe under these rules: mark with a dot only.
      canvas.drawCircle(_cell(c, 1, 6).center, c * 0.08, Paint()..color = Colors.white70);
    }

    // Home-entry square: chevron pointing into the home column.
    _paintArrow(canvas, _cell(c, 0, 7).center, c * 0.28, 0, base);
  }

  void _paintCentre(Canvas canvas, double c) {
    final centre = Offset(7.5 * c, 7.5 * c);
    for (final color in PlayerColor.values) {
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      canvas.rotate(color.index * pi / 2);
      canvas.translate(-centre.dx, -centre.dy);
      final path = Path()
        ..moveTo(6 * c, 6 * c)
        ..lineTo(6 * c, 9 * c)
        ..lineTo(centre.dx, centre.dy)
        ..close();
      final active = activeColors.contains(color);
      final base = active ? color.base : Color.lerp(color.base, Colors.grey, 0.55)!;
      final light = active ? color.light : Color.lerp(color.light, Colors.grey, 0.55)!;
      canvas.drawPath(
        path,
        Paint()
          ..shader = RadialGradient(
            colors: [light, base],
            radius: 0.9,
          ).createShader(Rect.fromCircle(center: Offset(6.4 * c, 7.5 * c), radius: c * 1.6)),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = c * 0.05
          ..color = Colors.white.withValues(alpha: 0.85),
      );
      canvas.restore();
    }
    // Centre medallion.
    canvas.drawCircle(centre, c * 0.42, Paint()..color = Colors.white);
    _paintStar(canvas, centre, c * 0.3, AppColors.gold);
  }

  void _paintArrow(Canvas canvas, Offset at, double size, double angle, Color color) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    final path = Path()
      ..moveTo(-size * 0.7, -size * 0.75)
      ..lineTo(size * 0.6, 0)
      ..lineTo(-size * 0.7, size * 0.75)
      ..lineTo(-size * 0.35, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  void _paintStar(Canvas canvas, Offset centre, double radius, Color color) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radius : radius * 0.45;
      final a = -pi / 2 + i * pi / 5;
      final p = centre + Offset(cos(a) * r, sin(a) * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(BoardPainter old) =>
      old.rules != rules ||
      old.quarterTurns != quarterTurns ||
      old.activeColors.length != activeColors.length ||
      !old.activeColors.containsAll(activeColors);
}
