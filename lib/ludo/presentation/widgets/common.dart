import 'dart:math';

import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../domain/models/player_color.dart';
import 'avatar_faces.dart';
import 'ludo_colors.dart';

export 'avatar_faces.dart';

// =============================================================================
// Background
// =============================================================================

/// Bright sky gradient with a faint, tilted pattern of Ludo doodles (dice,
/// pawns, stars). When [animated], the pattern drifts slowly diagonally.
class SkyBackground extends StatefulWidget {
  const SkyBackground({super.key, required this.child, this.animated = false});

  final Widget child;
  final bool animated;

  @override
  State<SkyBackground> createState() => _SkyBackgroundState();
}

class _SkyBackgroundState extends State<SkyBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void initState() {
    super.initState();
    if (widget.animated) _drift.repeat();
  }

  @override
  void didUpdateWidget(SkyBackground old) {
    super.didUpdateWidget(old);
    if (widget.animated && !_drift.isAnimating) _drift.repeat();
    if (!widget.animated && _drift.isAnimating) _drift.stop();
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.skyTop, AppColors.skyMid, AppColors.skyBottom],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Soft light in the middle, like a spotlight on the play area.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, 0.1),
                radius: 0.9,
                colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)],
              ),
            ),
          ),
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _drift,
              builder: (context, _) => CustomPaint(painter: _DoodlePainter(_drift.value)),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _DoodlePainter extends CustomPainter {
  _DoodlePainter(this.t);
  final double t;

  static const double _tile = 96;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = AppColors.skyPattern.withValues(alpha: 0.13);
    final stroke = Paint()
      ..color = AppColors.skyPattern.withValues(alpha: 0.13)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final shift = Offset(t * _tile, t * _tile * 2);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    var row = 0;
    for (var y = -_tile * 2; y < size.height + _tile * 2; y += _tile * 0.85, row++) {
      var col = 0;
      for (var x = -_tile * 2; x < size.width + _tile * 2; x += _tile, col++) {
        final dx = (row.isOdd ? _tile / 2 : 0) + shift.dx;
        final dy = shift.dy % (_tile * 0.85 * 2);
        var p = Offset(x + dx, y + dy);
        p = Offset(p.dx % (size.width + _tile * 2) - _tile, p.dy % (size.height + _tile * 2) - _tile);
        final kind = (row * 3 + col) % 4;
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(-0.3);
        _doodle(canvas, kind, fill, stroke);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  void _doodle(Canvas canvas, int kind, Paint fill, Paint stroke) {
    switch (kind) {
      case 0: // die
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-17, -17, 34, 34), const Radius.circular(8)),
          fill,
        );
        final hole = Paint()..color = AppColors.skyMid.withValues(alpha: 0.5);
        for (final o in const [Offset(-8, -8), Offset(0, 0), Offset(8, 8)]) {
          canvas.drawCircle(o, 3.6, hole);
        }
      case 1: // pawn
        final path = Path()
          ..moveTo(-12, 16)
          ..lineTo(12, 16)
          ..lineTo(5, -2)
          ..lineTo(-5, -2)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawCircle(const Offset(0, -9), 8, fill);
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 16), width: 30, height: 8), fill);
      case 2: // star in a ring
        canvas.drawCircle(Offset.zero, 18, stroke);
        canvas.drawPath(starPath(Offset.zero, 11), fill);
      default: // "6" badge
        canvas.drawCircle(Offset.zero, 17, stroke);
        final tp = TextPainter(
          text: TextSpan(
            text: '6',
            style: TextStyle(
              fontFamily: AppText.display,
              fontSize: 20,
              color: AppColors.skyPattern.withValues(alpha: 0.16),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_DoodlePainter old) => old.t != t;
}

/// Five-point star path centred on [c].
Path starPath(Offset c, double radius, {double inner = 0.46}) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final r = i.isEven ? radius : radius * inner;
    final a = -pi / 2 + i * pi / 5;
    final p = c + Offset(cos(a) * r, sin(a) * r);
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  return path..close();
}

// =============================================================================
// Text
// =============================================================================

/// Chunky game text: gradient (or solid) fill, thick dark outline and a 3D
/// extruded drop, like a casual-game logo.
class OutlinedText extends StatelessWidget {
  const OutlinedText(
    this.text, {
    super.key,
    this.size = 24,
    this.color = Colors.white,
    this.gradient,
    this.stroke = AppColors.outline,
    this.strokeWidth,
    this.depth,
    this.textAlign = TextAlign.center,
    this.maxLines = 1,
  });

  final String text;
  final double size;
  final Color color;
  final List<Color>? gradient;
  final Color stroke;
  final double? strokeWidth;
  final double? depth;
  final TextAlign textAlign;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final sw = strokeWidth ?? max(2.0, size * 0.13);
    final drop = depth ?? size * 0.07;
    TextStyle style(Paint? foreground, {Color? c}) => TextStyle(
      fontFamily: AppText.display,
      fontSize: size,
      height: 1.1,
      letterSpacing: size * 0.02,
      foreground: foreground,
      color: foreground == null ? c : null,
    );
    Text t(TextStyle s) =>
        Text(text, style: s, textAlign: textAlign, maxLines: maxLines, overflow: TextOverflow.ellipsis);

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeJoin = StrokeJoin.round
      ..color = stroke;
    Widget fill = t(style(null, c: color));
    final g = gradient;
    if (g != null) {
      fill = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) =>
            LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: g).createShader(r),
        child: fill,
      );
    }
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Stack(
        children: [
          if (drop > 0) Transform.translate(offset: Offset(0, drop), child: t(style(outline))),
          t(style(outline)),
          fill,
        ],
      ),
    );
  }
}

// =============================================================================
// Buttons
// =============================================================================

/// Scales down while pressed and gives tap feedback (sound + haptic).
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.feedback = true, this.pressedScale = 0.94});

  final Widget child;
  final VoidCallback? onTap;
  final bool feedback;
  final double pressedScale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTap: enabled
            ? () {
                if (widget.feedback) AppScope.of(context).tapFeedback();
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? widget.pressedScale : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Glossy, raised pill button with an outlined label.
class GameButton extends StatelessWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color = GlossColor.green,
    this.height = 56,
    this.expand = true,
    this.trailing,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final GlossColor color;
  final double height;
  final bool expand;

  /// Optional badge drawn at the button's top-right corner.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    final light = disabled ? const Color(0xFFD5DCEA) : color.light;
    final base = disabled ? const Color(0xFFAEB8CC) : color.base;
    final edge = disabled ? const Color(0xFF8590A8) : color.edge;
    final r = height * 0.4;
    final face = Container(
      height: height,
      decoration: BoxDecoration(
        color: edge,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: Color.lerp(edge, Colors.black, 0.25)!, width: 2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      padding: EdgeInsets.only(bottom: height * 0.1),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light, base]),
          borderRadius: BorderRadius.circular(r - 2),
        ),
        child: Stack(
          children: [
            // Gloss highlight across the upper half.
            Positioned(
              left: height * 0.22,
              right: height * 0.22,
              top: height * 0.07,
              height: height * 0.26,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.38),
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
            Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: height * 0.32),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        color: Colors.white,
                        size: height * 0.42,
                        shadows: [Shadow(color: edge, offset: const Offset(0, 2))],
                      ),
                      SizedBox(width: height * 0.14),
                    ],
                    Flexible(
                      child: OutlinedText(
                        label,
                        size: height * 0.38,
                        stroke: Color.lerp(edge, Colors.black, 0.2)!,
                        strokeWidth: height * 0.07,
                        depth: height * 0.035,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    Widget button = SizedBox(width: expand ? double.infinity : null, child: face);
    if (trailing != null) {
      button = Stack(
        clipBehavior: Clip.none,
        children: [
          button,
          Positioned(top: -10, right: -6, child: trailing!),
        ],
      );
    }
    return Pressable(onTap: onTap, child: button);
  }
}

/// Round glossy icon button (gear, back, pause…).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 46,
    this.color = GlossColor.purple,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;
  final GlossColor color;

  @override
  Widget build(BuildContext context) {
    final button = Pressable(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.only(bottom: size * 0.07),
        decoration: BoxDecoration(
          color: color.edge,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 6, offset: const Offset(0, 3))],
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.light, color.base],
            ),
          ),
          child: Icon(
            icon,
            color: Colors.white,
            size: size * 0.5,
            shadows: [Shadow(color: color.edge, offset: const Offset(0, 1.5))],
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

// =============================================================================
// Containers
// =============================================================================

/// Light rounded card with a white rim, used for grouped content.
class GameCard extends StatelessWidget {
  const GameCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor ?? AppColors.cardBorder, width: 3),
        boxShadow: [
          BoxShadow(color: AppColors.skyPattern.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 6)),
        ],
      ),
      // Own Material so ListTiles inside show ink splashes above the card colour.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// Popup with a purple header and light body, as used for every dialog.
class GamePopup extends StatelessWidget {
  const GamePopup({super.key, required this.title, required this.child, this.onClose, this.badge, this.maxWidth = 380});

  final String title;
  final Widget child;
  final VoidCallback? onClose;

  /// Optional widget overlapping the top edge (e.g. an avatar).
  final Widget? badge;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final badgeSpace = badge == null ? 0.0 : 54.0;
    final popup = Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 24, offset: const Offset(0, 12))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The close button sits inside the header's bounds: a child placed
            // outside its parent Stack is drawn but never receives taps.
            Stack(
              fit: StackFit.passthrough,
              children: [
                Container(
                  padding: EdgeInsets.fromLTRB(52, 14 + badgeSpace, 52, 14),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AppColors.purpleLight, AppColors.purple],
                    ),
                  ),
                  child: OutlinedText(title, size: 26, stroke: AppColors.purpleEdge),
                ),
                if (onClose != null)
                  Positioned(
                    right: 4,
                    top: badgeSpace,
                    bottom: 0,
                    width: 44,
                    child: Tooltip(
                      message: 'Close',
                      child: Pressable(
                        onTap: onClose,
                        child: SizedBox.expand(
                          child: Icon(
                            Icons.close_rounded,
                            color: Colors.white.withValues(alpha: 0.9),
                            size: 28,
                            shadows: const [Shadow(color: AppColors.purpleEdge, offset: Offset(0, 2))],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            // Dashed divider like a ticket edge.
            const _DashedDivider(),
            Flexible(
              child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 18), child: child),
            ),
          ],
        ),
      ),
    );
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Material(
            type: MaterialType.transparency,
            child: badge == null
                ? popup
                : Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.topCenter,
                    children: [
                      Padding(padding: const EdgeInsets.only(top: 40), child: popup),
                      badge!,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) => SizedBox(height: 3, child: CustomPaint(painter: _DashPainter()));
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.purple);
    final p = Paint()..color = Colors.white.withValues(alpha: 0.5);
    for (var x = 12.0; x < size.width - 12; x += 12) {
      canvas.drawRect(Rect.fromLTWH(x, 1, 6, 1.5), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Shows [builder] as a popup with a springy scale-in.
Future<T?> showGamePopup<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'Close',
    barrierColor: const Color(0xFF0B1B44).withValues(alpha: 0.55),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (context, _, _) => builder(context),
    transitionBuilder: (_, anim, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: ScaleTransition(
        scale: Tween(begin: 0.7, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Curves.elasticOut)),
        child: child,
      ),
    ),
  );
}

/// Yes/no confirmation in the game's popup style.
Future<bool> confirmPopup(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  GlossColor confirmColor = GlossColor.orange,
}) async {
  final result = await showGamePopup<bool>(
    context,
    builder: (context) => GamePopup(
      title: title,
      onClose: () => Navigator.pop(context, false),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center, style: AppText.body(16)),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: GameButton(
                  label: cancelLabel,
                  color: GlossColor.blue,
                  height: 50,
                  onTap: () => Navigator.pop(context, false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GameButton(
                  label: confirmLabel,
                  color: confirmColor,
                  height: 50,
                  onTap: () => Navigator.pop(context, true),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return result ?? false;
}

/// Outlined white section heading over the sky.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8, top: 6),
    child: Align(
      alignment: Alignment.centerLeft,
      child: OutlinedText(text, size: 20, stroke: AppColors.skyPattern, depth: 1.5),
    ),
  );
}

/// Sub-screen top bar: round back button and an outlined title.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          RoundIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          Expanded(child: OutlinedText(title, size: 30)),
          SizedBox(width: 46, child: trailing),
        ],
      ),
    );
  }
}

/// Small rounded label used for counters in the top bar.
class InfoPill extends StatelessWidget {
  const InfoPill({super.key, required this.icon, required this.text, this.iconColor = AppColors.gold, this.onTap});

  final IconData icon;
  final String text;
  final Color iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      height: 34,
      padding: const EdgeInsets.only(left: 4, right: 14),
      decoration: BoxDecoration(
        color: AppColors.purpleEdge.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [Color.lerp(iconColor, Colors.white, 0.4)!, iconColor]),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: Icon(icon, size: 15, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Flexible(child: OutlinedText(text, size: 16, stroke: AppColors.purpleEdge, depth: 0)),
        ],
      ),
    );
    return onTap == null ? pill : Pressable(onTap: onTap, child: pill);
  }
}

// =============================================================================
// Stars, avatars, logo
// =============================================================================

/// Three stars with the middle one raised, as on a level card.
class StarTrio extends StatelessWidget {
  const StarTrio({super.key, required this.filled, this.size = 56, this.animation});

  final int filled;
  final double size;

  /// Optional 0..1 animation that pops the stars in one by one.
  final Animation<double>? animation;

  @override
  Widget build(BuildContext context) {
    Widget star(int i) {
      final big = i == 1;
      final s = big ? size * 1.2 : size;
      Widget w = SizedBox.square(
        dimension: s,
        child: CustomPaint(painter: _StarPainter(filled: i < filled)),
      );
      final a = animation;
      if (a != null) {
        final curve = CurvedAnimation(
          parent: a,
          curve: Interval(0.15 + i * 0.22, 0.55 + i * 0.22, curve: Curves.elasticOut),
        );
        w = ScaleTransition(scale: curve, child: w);
      }
      return Padding(
        padding: EdgeInsets.only(bottom: big ? size * 0.35 : 0),
        child: Transform.rotate(angle: (i - 1) * 0.18, child: w),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [star(0), star(1), star(2)],
    );
  }
}

class _StarPainter extends CustomPainter {
  _StarPainter({required this.filled});
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final path = starPath(c, r * 0.95, inner: 0.5);
    canvas.drawPath(path.shift(Offset(0, r * 0.08)), Paint()..color = Colors.black.withValues(alpha: 0.18));
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: filled ? const [Color(0xFFFFF07A), Color(0xFFFFC21F)] : const [Color(0xFFDDE4F2), Color(0xFFB0BCD6)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.08
        ..strokeJoin = StrokeJoin.round
        ..color = filled ? const Color(0xFFE08A00) : const Color(0xFF8C99B8),
    );
    // Shine.
    canvas.drawCircle(c + Offset(-r * 0.2, -r * 0.18), r * 0.1, Paint()..color = Colors.white.withValues(alpha: 0.7));
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.filled != filled;
}

/// Number of avatar characters to pick from (see [AvatarFace]).
int get kAvatarCount => AvatarFace.values.length;

const List<Color> kAvatarColors = [
  Color(0xFFFF9F43),
  Color(0xFFEE5253),
  Color(0xFF10AC84),
  Color(0xFF2E86DE),
  Color(0xFF8854D0),
  Color(0xFFF368E0),
  Color(0xFF576574),
  Color(0xFF222F3E),
];

/// Round cartoon-character avatar in a white frame with a coloured ring and a
/// glossy shine, like a game profile picture.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({super.key, required this.face, required this.color, this.size = 56, this.badge, this.ring});

  final AvatarFace face;

  /// Background behind the character.
  final Color color;
  final double size;
  final Widget? badge;

  /// Colour of the ring inside the white frame; defaults to a darker [color].
  final Color? ring;

  factory PlayerAvatar.profile({required int iconIndex, required int colorIndex, double size = 56, Widget? badge}) =>
      PlayerAvatar(
        face: AvatarFace.at(iconIndex),
        color: kAvatarColors[colorIndex % kAvatarColors.length],
        size: size,
        badge: badge,
      );

  /// Default avatar for a seat with no profile: a robot for the computer,
  /// otherwise a different character per colour so players tell seats apart.
  factory PlayerAvatar.seat({required PlayerColor seat, required bool computer, double size = 56}) => PlayerAvatar(
    face: computer
        ? AvatarFace.robot
        : const [AvatarFace.boy, AvatarFace.girl, AvatarFace.cool, AvatarFace.pirate][seat.index],
    color: seat.base,
    ring: seat.dark,
    size: size,
  );

  @override
  Widget build(BuildContext context) {
    final frame = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.05),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 6, offset: const Offset(0, 3))],
      ),
      child: Container(
        padding: EdgeInsets.all(size * 0.035),
        decoration: BoxDecoration(shape: BoxShape.circle, color: ring ?? Color.lerp(color, Colors.black, 0.25)),
        child: ClipOval(
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: AvatarFacePainter(face, color)),
              // Glossy shine across the top.
              Align(
                alignment: const Alignment(-0.25, -0.78),
                child: FractionallySizedBox(
                  widthFactor: 0.6,
                  heightFactor: 0.2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(size),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.white.withValues(alpha: 0.5), Colors.white.withValues(alpha: 0)],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final avatar = Semantics(label: face.label, image: true, child: frame);
    if (badge == null) return avatar;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        Positioned(right: -size * 0.08, bottom: -size * 0.06, child: badge!),
      ],
    );
  }
}

/// The four-colour mark used as the app logo.
class LudoMark extends StatelessWidget {
  const LudoMark({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _MarkPainter()),
  );
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final r = s * 0.24;
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.shift(Offset(0, s * 0.06)), Radius.circular(r)),
      Paint()..color = AppColors.outline.withValues(alpha: 0.5),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.inflate(s * 0.035), Radius.circular(r * 1.1)),
      Paint()..color = Colors.white,
    );
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));
    final half = s / 2;
    final quads = {
      PlayerColor.red: Offset.zero,
      PlayerColor.green: Offset(half, 0),
      PlayerColor.blue: Offset(0, half),
      PlayerColor.yellow: Offset(half, half),
    };
    quads.forEach((c, o) {
      final q = o & Size(half, half);
      canvas.drawRect(q, Paint()..shader = LinearGradient(colors: [c.light, c.base]).createShader(q));
    });
    canvas.restore();
    final die = Rect.fromCenter(center: rect.center, width: s * 0.44, height: s * 0.44);
    canvas.drawRRect(
      RRect.fromRectAndRadius(die.shift(Offset(0, s * 0.025)), Radius.circular(s * 0.1)),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(die, Radius.circular(s * 0.1)), Paint()..color = Colors.white);
    final pip = Paint()..color = const Color(0xFF1B2440);
    final d = die.width * 0.26;
    for (final o in [Offset(-d, -d), Offset.zero, Offset(d, d)]) {
      canvas.drawCircle(die.center + o, s * 0.04, pip);
    }
    canvas.drawArc(
      Rect.fromCircle(center: rect.topLeft + Offset(s * 0.3, s * 0.3), radius: s * 0.22),
      pi,
      pi / 2,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.04
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Glossy pawn emblem (used beside the title, like a bubble on a logo).
class PawnEmblem extends StatelessWidget {
  const PawnEmblem({super.key, this.size = 48, this.color = PlayerColor.red});
  final double size;
  final PlayerColor color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white,
      border: Border.all(color: AppColors.purple, width: size * 0.08),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 6, offset: const Offset(0, 3))],
    ),
    padding: EdgeInsets.all(size * 0.1),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          colors: [color.light, color.base, color.dark],
          stops: const [0, 0.55, 1],
        ),
      ),
    ),
  );
}
