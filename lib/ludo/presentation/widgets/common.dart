import 'dart:math';

import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../domain/models/player_color.dart';
import 'ludo_colors.dart';

/// Deep navy backdrop with a faint diamond lattice, shared by every screen.
class GameBackground extends StatelessWidget {
  const GameBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.backgroundTop, AppColors.backgroundBottom],
        ),
      ),
      child: CustomPaint(painter: const _LatticePainter(), child: child),
    );
  }
}

class _LatticePainter extends CustomPainter {
  const _LatticePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.025)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const step = 44.0;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), paint);
      canvas.drawLine(Offset(x + size.height, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Scales down while pressed and gives tap feedback (sound + haptic).
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.feedback = true, this.pressedScale = 0.95});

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

enum GameButtonStyle { primary, secondary, ghost }

/// Chunky "game" button with a raised bottom edge.
class GameButton extends StatelessWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.style = GameButtonStyle.primary,
    this.height = 58,
    this.expand = true,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final GameButtonStyle style;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final (face, edge, fg) = switch (style) {
      GameButtonStyle.primary => (AppColors.gold, AppColors.goldDark, const Color(0xFF3A2400)),
      GameButtonStyle.secondary => (const Color(0xFF3D7BF2), const Color(0xFF2453B3), Colors.white),
      GameButtonStyle.ghost => (AppColors.surfaceHigh, AppColors.surface, AppColors.textPrimary),
    };
    final disabled = onTap == null;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, color: fg, size: height * 0.4), const SizedBox(width: 10)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.title(height * 0.36, color: fg),
          ),
        ),
      ],
    );
    return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: Pressable(
        onTap: onTap,
        child: Container(
          height: height,
          padding: EdgeInsets.only(bottom: height * 0.08),
          decoration: BoxDecoration(
            color: edge,
            borderRadius: BorderRadius.circular(height * 0.32),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 5)),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color.lerp(face, Colors.white, 0.18)!, face],
              ),
              borderRadius: BorderRadius.circular(height * 0.32),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Rounded translucent card used for grouped content.
class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.borderColor});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor ?? AppColors.outline, width: borderColor == null ? 1 : 2),
      ),
      // Own Material so ListTiles inside show ink splashes above the card colour.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
    child: Text(text, style: AppText.title(17, color: AppColors.textSecondary)),
  );
}

/// Top bar with a round back button and a centred title.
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
          Expanded(
            child: Text(title, textAlign: TextAlign.center, style: AppText.title(26)),
          ),
          SizedBox(width: 44, child: trailing),
        ],
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.onTap, this.tooltip, this.size = 44});
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;

  @override
  Widget build(BuildContext context) {
    final button = Pressable(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.surfaceHigh,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.outline),
        ),
        child: Icon(icon, color: AppColors.textPrimary, size: size * 0.52),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// The four-colour mark used as the app logo.
class LudoMark extends StatelessWidget {
  const LudoMark({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _MarkPainter()),
    );
  }
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final r = s * 0.22;
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.shift(Offset(0, s * 0.05)), Radius.circular(r)),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));
    final half = s / 2;
    final quads = {
      PlayerColor.red: const Offset(0, 0),
      PlayerColor.green: Offset(half, 0),
      PlayerColor.blue: Offset(0, half),
      PlayerColor.yellow: Offset(half, half),
    };
    quads.forEach((c, o) {
      final q = o & Size(half, half);
      canvas.drawRect(q, Paint()..shader = LinearGradient(colors: [c.light, c.base]).createShader(q));
    });
    canvas.restore();
    // Centre die.
    final die = Rect.fromCenter(center: rect.center, width: s * 0.44, height: s * 0.44);
    canvas.drawRRect(
      RRect.fromRectAndRadius(die.shift(Offset(0, s * 0.02)), Radius.circular(s * 0.1)),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(die, Radius.circular(s * 0.1)), Paint()..color = Colors.white);
    final pip = Paint()..color = const Color(0xFF1B2440);
    final d = die.width * 0.26;
    for (final o in [Offset(-d, -d), Offset.zero, Offset(d, d)]) {
      canvas.drawCircle(die.center + o, s * 0.04, pip);
    }
    // Gloss.
    canvas.drawArc(
      Rect.fromCircle(center: rect.topLeft + Offset(s * 0.3, s * 0.3), radius: s * 0.25),
      pi,
      pi / 2,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.03
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
