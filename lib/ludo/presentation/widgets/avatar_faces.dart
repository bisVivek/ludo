import 'dart:math';

import 'package:flutter/material.dart';

/// The cartoon characters a player can wear as their avatar. All are drawn
/// in code (no image assets), in the game's chunky outlined style.
///
/// The order is stored in settings as an index, so append new faces at the
/// end rather than reordering.
enum AvatarFace {
  boy('Leo'),
  girl('Mia'),
  king('King'),
  ninja('Ninja'),
  robot('Robo'),
  pirate('Pirate'),
  wizard('Wizard'),
  astronaut('Astro'),
  cool('Cool Kid');

  const AvatarFace(this.label);
  final String label;

  static AvatarFace at(int index) => values[index % values.length];
}

/// Paints [face] filling its box: a sunburst background in [background], the
/// character's shoulders and head. Clip it to a circle (the avatar frame
/// does) so the shoulders end at the rim.
class AvatarFacePainter extends CustomPainter {
  const AvatarFacePainter(this.face, this.background);

  final AvatarFace face;
  final Color background;

  static const Color ink = Color(0xFF3A2C4D);
  static const Color _skinLight = Color(0xFFFFD6B0);
  static const Color _skinTan = Color(0xFFF0BC8E);
  static const Color _skinBrown = Color(0xFFA8714A);
  static const Color _gold = Color(0xFFFFC93C);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width, size.height);
    _background(canvas);
    switch (face) {
      case AvatarFace.boy:
        _boy(canvas);
      case AvatarFace.girl:
        _girl(canvas);
      case AvatarFace.king:
        _king(canvas);
      case AvatarFace.ninja:
        _ninja(canvas);
      case AvatarFace.robot:
        _robot(canvas);
      case AvatarFace.pirate:
        _pirate(canvas);
      case AvatarFace.wizard:
        _wizard(canvas);
      case AvatarFace.astronaut:
        _astronaut(canvas);
      case AvatarFace.cool:
        _cool(canvas);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AvatarFacePainter old) => old.face != face || old.background != background;

  // ---------------------------------------------------------------------------
  // Building blocks (unit square, 0..1)
  // ---------------------------------------------------------------------------

  static const Offset _head = Offset(0.5, 0.53);
  static const double _headR = 0.26;
  static Rect get _headRect => Rect.fromCircle(center: _head, radius: _headR);

  Paint _fill(Color c) => Paint()..color = c;

  Paint _stroke([double w = 0.022, Color c = ink]) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = c;

  void _outlined(Canvas canvas, Path path, Color color, {double w = 0.022}) {
    canvas.drawPath(path, _fill(color));
    canvas.drawPath(path, _stroke(w));
  }

  void _background(Canvas canvas) {
    const rect = Rect.fromLTWH(0, 0, 1, 1);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.2),
          radius: 0.8,
          colors: [Color.lerp(background, Colors.white, 0.45)!, background],
        ).createShader(rect),
    );
    // Soft sunburst rays.
    final ray = _fill(Colors.white.withValues(alpha: 0.12));
    for (var i = 0; i < 12; i += 2) {
      final a0 = i * pi / 6, a1 = (i + 1) * pi / 6;
      canvas.drawPath(
        Path()
          ..moveTo(0.5, 0.5)
          ..lineTo(0.5 + cos(a0), 0.5 + sin(a0))
          ..lineTo(0.5 + cos(a1), 0.5 + sin(a1))
          ..close(),
        ray,
      );
    }
  }

  void _shoulders(Canvas canvas, Color shirt, {Color? collar}) {
    final body = Path()..addOval(Rect.fromCenter(center: const Offset(0.5, 1.08), width: 0.86, height: 0.56));
    _outlined(canvas, body, shirt);
    if (collar != null) {
      final v = Path()
        ..moveTo(0.4, 0.8)
        ..lineTo(0.5, 0.9)
        ..lineTo(0.6, 0.8)
        ..close();
      _outlined(canvas, v, collar, w: 0.016);
    }
  }

  void _headShape(Canvas canvas, Color skin, {bool ears = true}) {
    if (ears) {
      for (final dx in const [-1.0, 1.0]) {
        final ear = Path()..addOval(Rect.fromCircle(center: Offset(0.5 + dx * 0.255, 0.56), radius: 0.055));
        _outlined(canvas, ear, skin);
      }
    }
    _outlined(canvas, Path()..addOval(_headRect), skin, w: 0.024);
  }

  void _eyes(
    Canvas canvas, {
    double y = 0.53,
    double spread = 0.095,
    double look = 0,
    bool right = true,
    bool left = true,
  }) {
    for (final dx in [if (left) -1.0, if (right) 1.0]) {
      final c = Offset(0.5 + dx * spread, y);
      final white = Rect.fromCenter(center: c, width: 0.095, height: 0.115);
      canvas.drawOval(white, _fill(Colors.white));
      canvas.drawOval(white, _stroke(0.016));
      final pupil = c + Offset(look * 0.015, 0.012);
      canvas.drawCircle(pupil, 0.03, _fill(ink));
      canvas.drawCircle(pupil + const Offset(-0.011, -0.012), 0.011, _fill(Colors.white));
    }
  }

  void _brows(Canvas canvas, {double y = 0.45, double tilt = 0, Color color = ink}) {
    for (final dx in const [-1.0, 1.0]) {
      final x = 0.5 + dx * 0.095;
      canvas.drawLine(Offset(x - 0.04, y - dx * tilt), Offset(x + 0.04, y + dx * tilt), _stroke(0.022, color));
    }
  }

  void _cheeks(Canvas canvas) {
    final blush = _fill(const Color(0xFFFF7A8A).withValues(alpha: 0.45));
    canvas.drawOval(Rect.fromCenter(center: const Offset(0.33, 0.63), width: 0.07, height: 0.045), blush);
    canvas.drawOval(Rect.fromCenter(center: const Offset(0.67, 0.63), width: 0.07, height: 0.045), blush);
  }

  void _smile(Canvas canvas, {double y = 0.63, double w = 0.13}) {
    canvas.drawArc(
      Rect.fromCenter(center: Offset(0.5, y - 0.02), width: w, height: 0.09),
      0.15 * pi,
      0.7 * pi,
      false,
      _stroke(0.022),
    );
  }

  /// Open, laughing mouth with a tongue.
  void _grin(Canvas canvas, {double y = 0.64, double w = 0.15}) {
    final mouth = Path()
      ..moveTo(0.5 - w / 2, y - 0.02)
      ..quadraticBezierTo(0.5, y - 0.005, 0.5 + w / 2, y - 0.02)
      ..quadraticBezierTo(0.5 + w / 2, y + 0.085, 0.5, y + 0.085)
      ..quadraticBezierTo(0.5 - w / 2, y + 0.085, 0.5 - w / 2, y - 0.02)
      ..close();
    canvas.drawPath(mouth, _fill(const Color(0xFF8E2C3C)));
    canvas.save();
    canvas.clipPath(mouth);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0.5, y + 0.08), width: w * 0.6, height: 0.07),
      _fill(const Color(0xFFFF7E8E)),
    );
    canvas.drawRect(Rect.fromLTWH(0.5 - w / 2, y - 0.03, w, 0.03), _fill(Colors.white));
    canvas.restore();
    canvas.drawPath(mouth, _stroke(0.02));
  }

  void _star(Canvas canvas, Offset c, double r, Color color) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = -pi / 2 + i * pi / 5;
      final p = c + Offset(cos(a) * rr, sin(a) * rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    _outlined(canvas, path..close(), color, w: 0.012);
  }

  /// Hair (or a cap) covering the top of the head down to [line], with a
  /// zig-zag fringe when [spiky].
  Path _fringe({double line = 0.47, bool spiky = false}) {
    final path = Path()..moveTo(_head.dx - _headR - 0.012, line);
    path.arcTo(_headRect.inflate(0.012), pi, pi, false);
    if (spiky) {
      const xs = [0.68, 0.6, 0.5, 0.41, 0.32];
      for (var i = 0; i < xs.length; i++) {
        path.lineTo(xs[i], i.isEven ? line - 0.08 : line - 0.01);
      }
    } else {
      path.quadraticBezierTo(0.6, line - 0.12, 0.38, line - 0.06);
      path.quadraticBezierTo(0.3, line - 0.03, _head.dx - _headR - 0.012, line);
    }
    return path..close();
  }

  // ---------------------------------------------------------------------------
  // Characters
  // ---------------------------------------------------------------------------

  void _boy(Canvas canvas) {
    const hair = Color(0xFF7A4520);
    _shoulders(canvas, const Color(0xFF3FA9F5), collar: Colors.white);
    _headShape(canvas, _skinLight);
    // Spikes on top, then the fringe.
    final spikes = Path()
      ..moveTo(0.36, 0.33)
      ..lineTo(0.4, 0.17)
      ..lineTo(0.48, 0.28)
      ..lineTo(0.56, 0.15)
      ..lineTo(0.6, 0.29)
      ..lineTo(0.7, 0.22)
      ..lineTo(0.68, 0.36)
      ..close();
    _outlined(canvas, spikes, hair);
    _outlined(canvas, _fringe(spiky: true), hair);
    _brows(canvas, y: 0.455, tilt: -0.008, color: hair);
    _eyes(canvas);
    _cheeks(canvas);
    _grin(canvas);
  }

  void _girl(Canvas canvas) {
    const hair = Color(0xFF4A2A1A);
    // Long hair behind the head and shoulders.
    final back = Path()
      ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(0.2, 0.3, 0.8, 0.86), const Radius.circular(0.2)));
    _outlined(canvas, back, hair);
    _shoulders(canvas, const Color(0xFFFF6FAE), collar: Colors.white);
    _headShape(canvas, _skinLight, ears: false);
    _outlined(canvas, _fringe(line: 0.46), hair);
    // Bow.
    const bow = Color(0xFFFF4F8B);
    const c = Offset(0.7, 0.3);
    for (final dx in const [-1.0, 1.0]) {
      final wing = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + dx * 0.1, c.dy - 0.06)
        ..lineTo(c.dx + dx * 0.1, c.dy + 0.06)
        ..close();
      _outlined(canvas, wing, bow, w: 0.016);
    }
    _outlined(canvas, Path()..addOval(Rect.fromCircle(center: c, radius: 0.03)), bow, w: 0.016);
    _eyes(canvas, look: -0.6);
    // Lashes.
    for (final dx in const [-1.0, 1.0]) {
      final x = 0.5 + dx * 0.095 + dx * 0.045;
      canvas.drawLine(Offset(x, 0.5), Offset(x + dx * 0.025, 0.485), _stroke(0.014));
    }
    _cheeks(canvas);
    _smile(canvas);
  }

  void _king(Canvas canvas) {
    const beard = Color(0xFF9A5B2E);
    _shoulders(canvas, const Color(0xFFB0303F), collar: _gold);
    _headShape(canvas, _skinTan);
    // Beard around the chin.
    final b = Path()
      ..moveTo(0.27, 0.56)
      ..quadraticBezierTo(0.3, 0.88, 0.5, 0.88)
      ..quadraticBezierTo(0.7, 0.88, 0.73, 0.56)
      ..quadraticBezierTo(0.62, 0.66, 0.5, 0.66)
      ..quadraticBezierTo(0.38, 0.66, 0.27, 0.56)
      ..close();
    _outlined(canvas, b, beard);
    // Moustache.
    for (final dx in const [-1.0, 1.0]) {
      final m = Path()
        ..moveTo(0.5, 0.63)
        ..quadraticBezierTo(0.5 + dx * 0.06, 0.58, 0.5 + dx * 0.13, 0.63)
        ..quadraticBezierTo(0.5 + dx * 0.07, 0.67, 0.5, 0.65)
        ..close();
      _outlined(canvas, m, beard, w: 0.016);
    }
    // Crown.
    final crown = Path()
      ..moveTo(0.3, 0.36)
      ..lineTo(0.28, 0.16)
      ..lineTo(0.39, 0.26)
      ..lineTo(0.5, 0.11)
      ..lineTo(0.61, 0.26)
      ..lineTo(0.72, 0.16)
      ..lineTo(0.7, 0.36)
      ..close();
    _outlined(canvas, crown, _gold);
    canvas.drawRect(const Rect.fromLTRB(0.31, 0.31, 0.69, 0.355), _fill(const Color(0xFFE0A21C)));
    for (final (x, color) in const [(0.39, Color(0xFFE84545)), (0.5, Color(0xFF3FA9F5)), (0.61, Color(0xFF2ECC71))]) {
      canvas.drawCircle(Offset(x, 0.3), 0.025, _fill(color));
      canvas.drawCircle(Offset(x, 0.3), 0.025, _stroke(0.012));
    }
    _brows(canvas, y: 0.44, tilt: 0.006, color: beard);
    _eyes(canvas, y: 0.51);
    _cheeks(canvas);
  }

  void _ninja(Canvas canvas) {
    const cloth = Color(0xFF2E3354);
    const band = Color(0xFFE84545);
    _shoulders(canvas, cloth);
    // Headband tails behind the head.
    for (final (dy, len) in const [(-0.02, 0.15), (0.05, 0.12)]) {
      final tail = Path()
        ..moveTo(0.72, 0.4)
        ..quadraticBezierTo(0.8, 0.36 + dy, 0.72 + len + 0.05, 0.38 + dy * 2)
        ..quadraticBezierTo(0.8, 0.44 + dy, 0.72, 0.44)
        ..close();
      _outlined(canvas, tail, band, w: 0.016);
    }
    _headShape(canvas, cloth, ears: false);
    // Eye slit showing skin.
    final slit = Path()
      ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(0.29, 0.46, 0.71, 0.61), const Radius.circular(0.07)));
    _outlined(canvas, slit, _skinTan, w: 0.016);
    // Headband.
    canvas.drawRect(const Rect.fromLTRB(0.25, 0.37, 0.75, 0.43), _fill(band));
    canvas.drawRect(const Rect.fromLTRB(0.25, 0.37, 0.75, 0.43), _stroke(0.016));
    canvas.drawRect(const Rect.fromLTRB(0.44, 0.365, 0.56, 0.435), _fill(const Color(0xFFC9CED8)));
    canvas.drawRect(const Rect.fromLTRB(0.44, 0.365, 0.56, 0.435), _stroke(0.014));
    _eyes(canvas, y: 0.54, look: 0.8);
    // Determined brows.
    _brows(canvas, y: 0.49, tilt: 0.014);
  }

  void _robot(Canvas canvas) {
    const metal = Color(0xFFC3CEDD);
    const dark = Color(0xFF8C9AB0);
    _shoulders(canvas, dark);
    // Antenna.
    canvas.drawLine(const Offset(0.5, 0.27), const Offset(0.5, 0.15), _stroke(0.022));
    _outlined(
      canvas,
      Path()..addOval(Rect.fromCircle(center: const Offset(0.5, 0.14), radius: 0.04)),
      const Color(0xFFFF5252),
    );
    // Ear bolts.
    for (final dx in const [-1.0, 1.0]) {
      final ear = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(0.5 + dx * 0.27, 0.53), width: 0.07, height: 0.14),
            const Radius.circular(0.02),
          ),
        );
      _outlined(canvas, ear, dark);
    }
    final head = Path()
      ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(0.25, 0.27, 0.75, 0.77), const Radius.circular(0.1)));
    _outlined(canvas, head, metal, w: 0.024);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(0.29, 0.3, 0.71, 0.36), const Radius.circular(0.03)),
      _fill(Colors.white.withValues(alpha: 0.55)),
    );
    // Visor eyes.
    for (final dx in const [-1.0, 1.0]) {
      final eye = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0.5 + dx * 0.1, 0.48), width: 0.13, height: 0.1),
        const Radius.circular(0.03),
      );
      canvas.drawRRect(eye, _fill(const Color(0xFF2A2F45)));
      canvas.drawRRect(eye, _stroke(0.016));
      canvas.drawCircle(Offset(0.5 + dx * 0.1, 0.485), 0.03, _fill(const Color(0xFF4DE8FF)));
      canvas.drawCircle(Offset(0.5 + dx * 0.1 - 0.012, 0.472), 0.01, _fill(Colors.white));
    }
    // Speaker-grill mouth.
    final grill = RRect.fromRectAndRadius(const Rect.fromLTRB(0.37, 0.6, 0.63, 0.69), const Radius.circular(0.03));
    canvas.drawRRect(grill, _fill(const Color(0xFF2A2F45)));
    for (var i = 1; i < 5; i++) {
      final x = 0.37 + i * 0.052;
      canvas.drawLine(Offset(x, 0.61), Offset(x, 0.68), _stroke(0.012, const Color(0xFF4DE8FF)));
    }
    canvas.drawRRect(grill, _stroke(0.016));
    // Cheek bolts.
    for (final dx in const [-1.0, 1.0]) {
      canvas.drawCircle(Offset(0.5 + dx * 0.19, 0.66), 0.018, _fill(dark));
    }
  }

  void _pirate(Canvas canvas) {
    const bandana = Color(0xFFE84545);
    _shoulders(canvas, const Color(0xFFF5F0E6), collar: const Color(0xFF2E3354));
    // Stripes on the shirt.
    for (final y in const [0.88, 0.95]) {
      canvas.drawLine(Offset(0.2, y), Offset(0.8, y), _stroke(0.02, const Color(0xFFE84545)));
    }
    _headShape(canvas, _skinTan);
    // Gold earring.
    canvas.drawCircle(const Offset(0.24, 0.64), 0.025, _stroke(0.014, const Color(0xFFE0A21C)));
    // Bandana and its knot.
    final knot = Path()
      ..moveTo(0.26, 0.42)
      ..lineTo(0.14, 0.36)
      ..lineTo(0.17, 0.5)
      ..close();
    _outlined(canvas, knot, bandana, w: 0.016);
    _outlined(canvas, _fringe(line: 0.43, spiky: false), bandana);
    final dot = _fill(Colors.white);
    for (final o in const [Offset(0.4, 0.33), Offset(0.55, 0.3), Offset(0.66, 0.38), Offset(0.47, 0.4)]) {
      canvas.drawCircle(o, 0.016, dot);
    }
    // Eye patch with its strap.
    canvas.drawLine(const Offset(0.28, 0.43), const Offset(0.74, 0.6), _stroke(0.018));
    _outlined(canvas, Path()..addOval(Rect.fromCircle(center: const Offset(0.595, 0.535), radius: 0.055)), ink);
    _eyes(canvas, right: false, look: 0.5);
    _brows(canvas, y: 0.46, tilt: 0.01);
    _grin(canvas, w: 0.17);
  }

  void _wizard(Canvas canvas) {
    const robe = Color(0xFF6C4AB6);
    _shoulders(canvas, robe);
    _headShape(canvas, _skinLight);
    // Long white beard.
    final beard = Path()
      ..moveTo(0.27, 0.56)
      ..quadraticBezierTo(0.28, 0.82, 0.5, 0.97)
      ..quadraticBezierTo(0.72, 0.82, 0.73, 0.56)
      ..quadraticBezierTo(0.62, 0.68, 0.5, 0.66)
      ..quadraticBezierTo(0.38, 0.68, 0.27, 0.56)
      ..close();
    _outlined(canvas, beard, Colors.white);
    _smile(canvas, y: 0.65, w: 0.1);
    // Pointed hat with a curled tip and brim.
    final hat = Path()
      ..moveTo(0.25, 0.42)
      ..quadraticBezierTo(0.45, 0.25, 0.6, 0.04)
      ..quadraticBezierTo(0.7, 0.03, 0.72, 0.1)
      ..quadraticBezierTo(0.66, 0.08, 0.64, 0.12)
      ..quadraticBezierTo(0.66, 0.3, 0.75, 0.42)
      ..close();
    _outlined(canvas, hat, robe);
    final brim = Path()..addOval(Rect.fromCenter(center: const Offset(0.5, 0.42), width: 0.62, height: 0.1));
    _outlined(canvas, brim, const Color(0xFF5A3A9E));
    _star(canvas, const Offset(0.52, 0.27), 0.05, _gold);
    _star(canvas, const Offset(0.64, 0.2), 0.025, _gold);
    _brows(canvas, y: 0.475, tilt: -0.006, color: Colors.white);
    _eyes(canvas, y: 0.54);
    _cheeks(canvas);
  }

  void _astronaut(Canvas canvas) {
    const suit = Color(0xFFF2F4F8);
    _shoulders(canvas, suit);
    // Mission patch.
    canvas.drawCircle(const Offset(0.66, 0.9), 0.04, _fill(const Color(0xFF3FA9F5)));
    canvas.drawCircle(const Offset(0.66, 0.9), 0.04, _stroke(0.012));
    // Helmet shell.
    final helmet = Path()..addOval(Rect.fromCircle(center: const Offset(0.5, 0.52), radius: 0.34));
    _outlined(canvas, helmet, suit, w: 0.026);
    for (final dx in const [-1.0, 1.0]) {
      final light = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(0.5 + dx * 0.34, 0.52), width: 0.06, height: 0.14),
            const Radius.circular(0.02),
          ),
        );
      _outlined(canvas, light, const Color(0xFFFF9F43), w: 0.016);
    }
    // Face behind the glass.
    _headShape(canvas, _skinTan, ears: false);
    _outlined(canvas, _fringe(line: 0.44), const Color(0xFF3B2416));
    _eyes(canvas, y: 0.54, look: -0.4);
    _cheeks(canvas);
    _smile(canvas, y: 0.65);
    // Visor tint and glare.
    canvas.drawOval(_headRect.inflate(0.02), Paint()..color = const Color(0xFF7FD4FF).withValues(alpha: 0.18));
    canvas.drawArc(
      _headRect.deflate(0.03),
      1.1 * pi,
      0.35 * pi,
      false,
      _stroke(0.026, Colors.white.withValues(alpha: 0.85)),
    );
    canvas.drawOval(_headRect.inflate(0.02), _stroke(0.02));
  }

  void _cool(Canvas canvas) {
    const hair = Color(0xFF2B1B12);
    // Afro: bumpy circle behind the head.
    final afro = Path();
    for (var i = 0; i < 9; i++) {
      final a = pi + i * pi / 8;
      afro.addOval(Rect.fromCircle(center: Offset(0.5 + cos(a) * 0.25, 0.44 + sin(a) * 0.22), radius: 0.1));
    }
    afro.addOval(Rect.fromCircle(center: const Offset(0.5, 0.4), radius: 0.24));
    canvas.drawPath(afro, _stroke(0.044));
    canvas.drawPath(afro, _fill(hair));
    _shoulders(canvas, const Color(0xFFFFC93C), collar: const Color(0xFF2E3354));
    _headShape(canvas, _skinBrown);
    // Sunglasses.
    for (final dx in const [-1.0, 1.0]) {
      final lens = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0.5 + dx * 0.1, 0.52), width: 0.16, height: 0.11),
        const Radius.circular(0.04),
      );
      canvas.drawRRect(lens, _fill(const Color(0xFF1C1F2E)));
      canvas.drawRRect(lens, _stroke(0.016));
      canvas.drawLine(
        Offset(0.5 + dx * 0.1 - 0.045, 0.495),
        Offset(0.5 + dx * 0.1 - 0.015, 0.48),
        _stroke(0.014, Colors.white.withValues(alpha: 0.8)),
      );
    }
    canvas.drawLine(const Offset(0.47, 0.5), const Offset(0.53, 0.5), _stroke(0.018));
    canvas.drawLine(const Offset(0.26, 0.5), const Offset(0.32, 0.505), _stroke(0.018));
    canvas.drawLine(const Offset(0.74, 0.5), const Offset(0.68, 0.505), _stroke(0.018));
    // Smirk.
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(0.53, 0.62), width: 0.13, height: 0.08),
      0.1 * pi,
      0.6 * pi,
      false,
      _stroke(0.022),
    );
  }
}
