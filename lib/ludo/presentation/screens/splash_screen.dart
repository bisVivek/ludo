import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../domain/models/player_color.dart';
import '../widgets/common.dart';
import '../widgets/dice_view.dart';
import '../widgets/token_view.dart';
import 'home_screen.dart';

/// Title screen: drifting doodle sky, floating dice and pawns behind a bouncy
/// logo, and a pulsing Play button that opens the hub.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..forward();
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 6))
    ..repeat();
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  bool _leaving = false;

  @override
  void dispose() {
    _intro.dispose();
    _float.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _play() {
    if (_leaving) return;
    _leaving = true;
    Navigator.of(context).pushReplacement(HomeScreen.route());
  }

  Animation<double> _seg(double a, double b, Curve curve) => CurvedAnimation(
    parent: _intro,
    curve: Interval(a, b, curve: curve),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SkyBackground(
        animated: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _FloatingPieces(animation: _float, intro: _seg(0, 0.6, Curves.easeOut)),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  final scale = (min(box.maxWidth / 400, box.maxHeight / 720)).clamp(0.7, 1.3);
                  return Column(
                    children: [
                      const Spacer(flex: 3),
                      ScaleTransition(
                        scale: _seg(0, 0.45, Curves.elasticOut),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            LudoMark(size: 120 * scale),
                            Positioned(
                              right: -18 * scale,
                              top: -14 * scale,
                              child: RotationTransition(
                                turns: Tween(begin: -0.6, end: 0.0).animate(_seg(0.2, 0.7, Curves.easeOutBack)),
                                child: PawnEmblem(size: 44 * scale, color: PlayerColor.green),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 18 * scale),
                      ScaleTransition(
                        scale: _seg(0.15, 0.6, Curves.elasticOut),
                        child: OutlinedText(
                          'LUDO',
                          size: 96 * scale,
                          gradient: const [Color(0xFFFFF07A), Color(0xFFFFB020), Color(0xFFFF6A1A)],
                          stroke: AppColors.outline,
                          strokeWidth: 13 * scale,
                          depth: 8 * scale,
                        ),
                      ),
                      SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.8),
                          end: Offset.zero,
                        ).animate(_seg(0.3, 0.7, Curves.easeOutBack)),
                        child: FadeTransition(
                          opacity: _seg(0.3, 0.6, Curves.easeOut),
                          child: OutlinedText(
                            'OFFLINE',
                            size: 40 * scale,
                            gradient: const [Color(0xFFBFE6FF), Color(0xFF4FA3FF), Color(0xFF3550E0)],
                            stroke: AppColors.outline,
                            strokeWidth: 8 * scale,
                            depth: 4 * scale,
                          ),
                        ),
                      ),
                      const Spacer(flex: 3),
                      FadeTransition(
                        opacity: _seg(0.55, 0.85, Curves.easeOut),
                        child: ScaleTransition(
                          scale: Tween(
                            begin: 1.0,
                            end: 1.06,
                          ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
                          child: SizedBox(
                            width: 230 * scale,
                            child: GameButton(label: 'Play', height: 72 * scale, onTap: _play),
                          ),
                        ),
                      ),
                      const Spacer(flex: 2),
                      FadeTransition(
                        opacity: _seg(0.7, 1, Curves.easeOut),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            '100% offline · no ads · no account',
                            style: AppText.body(13, color: Colors.white).copyWith(
                              shadows: const [Shadow(color: AppColors.skyPattern, offset: Offset(0, 1.5))],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A piece floating in the splash background.
class _Piece {
  const _Piece(this.x, this.y, this.size, this.phase, {this.die, this.pawn});
  final double x, y, size, phase;
  final int? die;
  final PlayerColor? pawn;
}

const _pieces = [
  _Piece(0.12, 0.10, 54, 0.0, die: 6),
  _Piece(0.86, 0.16, 40, 0.3, pawn: PlayerColor.red),
  _Piece(0.08, 0.44, 38, 0.55, pawn: PlayerColor.blue),
  _Piece(0.90, 0.48, 48, 0.15, die: 3),
  _Piece(0.16, 0.76, 46, 0.7, die: 5),
  _Piece(0.84, 0.80, 42, 0.45, pawn: PlayerColor.yellow),
  _Piece(0.52, 0.93, 34, 0.85, pawn: PlayerColor.green),
  _Piece(0.50, 0.05, 30, 0.6, die: 1),
];

class _FloatingPieces extends StatelessWidget {
  const _FloatingPieces({required this.animation, required this.intro});
  final Animation<double> animation;
  final Animation<double> intro;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: Listenable.merge([animation, intro]),
          builder: (context, _) {
            final t = animation.value;
            return Stack(
              children: [
                for (final p in _pieces)
                  Positioned(
                    left: p.x * box.maxWidth - p.size / 2,
                    top: p.y * box.maxHeight - p.size / 2 + sin((t + p.phase) * 2 * pi) * 10,
                    child: Opacity(
                      opacity: intro.value * 0.9,
                      child: Transform.rotate(
                        angle: sin((t + p.phase) * 2 * pi) * 0.25 + (p.die != null ? 0.3 : 0),
                        child: Transform.scale(scale: 0.5 + 0.5 * intro.value, child: _pieceWidget(p)),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _pieceWidget(_Piece p) {
    if (p.die != null) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(p.size * 0.22),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 6, offset: const Offset(0, 4))],
        ),
        child: SizedBox.square(
          dimension: p.size,
          child: CustomPaint(
            painter: DiceFacePainter(value: p.die!, pipColor: const Color(0xFF1B2440)),
          ),
        ),
      );
    }
    final c = p.pawn!;
    return SizedBox(
      width: p.size,
      height: p.size * 1.5,
      child: CustomPaint(painter: PawnPainter(c)),
    );
  }
}
