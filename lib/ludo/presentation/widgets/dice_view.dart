import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../domain/models/player_color.dart';
import 'ludo_colors.dart';

/// Pip layout for a face, on a 3×3 grid of (-1, 0, 1).
const Map<int, List<Offset>> _pips = {
  1: [Offset(0, 0)],
  2: [Offset(-1, -1), Offset(1, 1)],
  3: [Offset(-1, -1), Offset(0, 0), Offset(1, 1)],
  4: [Offset(-1, -1), Offset(1, -1), Offset(-1, 1), Offset(1, 1)],
  5: [Offset(-1, -1), Offset(1, -1), Offset(0, 0), Offset(-1, 1), Offset(1, 1)],
  6: [Offset(-1, -1), Offset(1, -1), Offset(-1, 0), Offset(1, 0), Offset(-1, 1), Offset(1, 1)],
};

class DiceFacePainter extends CustomPainter {
  const DiceFacePainter({required this.value, required this.pipColor});
  final int value;
  final Color pipColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.22));
    canvas.drawRRect(rr.shift(Offset(0, s * 0.06)), Paint()..color = const Color(0xFFB9BCD0));
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFE7E9F3)],
        ).createShader(rect),
    );
    final pip = Paint()..color = pipColor;
    final shine = Paint()..color = Colors.white.withValues(alpha: 0.35);
    final gap = s * 0.26;
    for (final o in _pips[value.clamp(1, 6)]!) {
      final p = rect.center + o * gap;
      canvas.drawCircle(p, s * 0.09, pip);
      canvas.drawCircle(p - Offset(s * 0.025, s * 0.025), s * 0.03, shine);
    }
  }

  @override
  bool shouldRepaint(DiceFacePainter old) => old.value != value || old.pipColor != pipColor;
}

/// Interactive die: tumbles while [rolling], settles with a bounce, and
/// bobs gently when it is the player's turn to tap it.
class DiceView extends StatefulWidget {
  const DiceView({
    super.key,
    required this.value,
    required this.rolling,
    required this.color,
    required this.size,
    this.onTap,
  });

  final int? value;
  final bool rolling;
  final PlayerColor color;
  final double size;

  /// Non-null when the die can be tapped to roll.
  final VoidCallback? onTap;

  @override
  State<DiceView> createState() => _DiceViewState();
}

class _DiceViewState extends State<DiceView> with TickerProviderStateMixin {
  late final AnimationController _tumble = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  late final AnimationController _invite = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  final _random = Random();
  Timer? _faceTimer;
  int _face = 1;

  @override
  void initState() {
    super.initState();
    _face = widget.value ?? 6;
    _sync(null);
  }

  @override
  void didUpdateWidget(DiceView old) {
    super.didUpdateWidget(old);
    _sync(old);
  }

  void _sync(DiceView? old) {
    if (widget.rolling && !(old?.rolling ?? false)) {
      _tumble.repeat();
      _faceTimer?.cancel();
      _faceTimer = Timer.periodic(const Duration(milliseconds: 75), (_) {
        if (mounted) setState(() => _face = _random.nextInt(6) + 1);
      });
    } else if (!widget.rolling && (old?.rolling ?? false)) {
      _faceTimer?.cancel();
      _tumble.stop();
      _tumble.value = 0;
      _face = widget.value ?? _face;
      _settle.forward(from: 0);
    } else if (!widget.rolling && widget.value != null && widget.value != _face) {
      _face = widget.value!;
    }

    final inviting = widget.onTap != null && !widget.rolling;
    if (inviting && !_invite.isAnimating) {
      _invite.repeat(reverse: true);
    } else if (!inviting && _invite.isAnimating) {
      _invite.stop();
      _invite.value = 0;
    }
  }

  @override
  void dispose() {
    _faceTimer?.cancel();
    _tumble.dispose();
    _settle.dispose();
    _invite.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final face = CustomPaint(
      size: Size.square(s),
      painter: DiceFacePainter(value: _face, pipColor: _face == 6 ? widget.color.dark : const Color(0xFF1B2440)),
    );
    return Semantics(
      button: widget.onTap != null,
      label: widget.rolling
          ? 'Rolling dice'
          : widget.onTap != null
          ? 'Roll dice'
          : 'Dice showing ${widget.value ?? '-'}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: Listenable.merge([_tumble, _settle, _invite]),
          child: face,
          builder: (context, child) {
            final spin = _tumble.value * 2 * pi;
            final settle = Curves.elasticOut.transform(_settle.value);
            final invite = Curves.easeInOut.transform(_invite.value);
            final matrix = Matrix4.identity()
              ..setEntry(3, 2, 0.0025)
              ..translateByDouble(
                0.0,
                -s * 0.12 * invite - (widget.rolling ? s * 0.08 * sin(spin * 2).abs() : 0),
                0.0,
                1.0,
              )
              ..rotateX(widget.rolling ? sin(spin) * 0.7 : 0)
              ..rotateY(widget.rolling ? cos(spin) * 0.7 : 0)
              ..rotateZ(widget.rolling ? spin : (1 - settle) * 0.4)
              ..scaleByDouble(0.85 + 0.15 * settle, 0.85 + 0.15 * settle, 1.0, 1.0);
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (widget.onTap != null)
                  Container(
                    width: s * (1.15 + 0.15 * invite),
                    height: s * (1.15 + 0.15 * invite),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(s * 0.3),
                      boxShadow: [
                        BoxShadow(
                          color: widget.color.light.withValues(alpha: 0.55 + 0.3 * invite),
                          blurRadius: s * 0.35,
                          spreadRadius: s * 0.02,
                        ),
                      ],
                    ),
                  ),
                Transform(alignment: Alignment.center, transform: matrix, child: child),
              ],
            );
          },
        ),
      ),
    );
  }
}
