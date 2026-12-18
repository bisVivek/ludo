import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/game_controller.dart';
import '../../domain/board/board_layout.dart';
import '../../domain/models/move.dart';
import '../../domain/models/player.dart';
import '../../domain/models/player_color.dart';
import 'board_painter.dart';
import 'ludo_colors.dart';
import 'token_view.dart';

/// The playable board: static painted board + animated token layer.
///
/// [tilt] (0..1) blends between the flat top-down board and a 3D view in
/// which the board leans back in perspective and tokens become standing
/// pawns. Taps are resolved in screen space to the nearest movable token, so
/// pieces stay easy to hit in both views and on small phones.
class LudoBoardView extends StatefulWidget {
  const LudoBoardView({super.key, required this.controller, required this.size, this.tilt = 0, this.quarterTurns = 0});

  final GameController controller;
  final double size;
  final double tilt;

  /// Clockwise quarter turns of the whole board (see
  /// [BoardLayout.viewTurnsFor]). Tokens are placed in the turned board but
  /// stay upright.
  final int quarterTurns;

  /// Maximum lean of the board in 3D, in radians.
  static const double maxTilt = 0.62;

  /// Board-plane → screen transform for a given [tilt].
  static Matrix4 boardMatrix(double size, double tilt) {
    final c = size / 2;
    final k = 1 - 0.1 * tilt;
    return Matrix4.identity()
      ..translateByDouble(c, c + size * 0.04 * tilt, 0, 1)
      ..scaleByDouble(k, k, 1, 1)
      ..multiply(Matrix4.identity()..setEntry(3, 2, 0.5 * tilt / size))
      ..rotateX(-maxTilt * tilt)
      ..translateByDouble(-c, -c, 0, 1);
  }

  @override
  State<LudoBoardView> createState() => _LudoBoardViewState();
}

class _TokenPlacement {
  _TokenPlacement(this.ref, this.centre, this.size);
  final TokenRef ref;
  final Offset centre;
  final double size;
}

class _LudoBoardViewState extends State<LudoBoardView> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

  GameController get _c => widget.controller;
  bool get _standing => widget.tilt > 0.5;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChange);
    _onChange();
  }

  @override
  void didUpdateWidget(LudoBoardView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onChange);
      widget.controller.addListener(_onChange);
    }
  }

  void _onChange() {
    final wantPulse = _c.movableTokens.isNotEmpty;
    if (wantPulse && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!wantPulse && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _pulse.dispose();
    super.dispose();
  }

  List<_TokenPlacement> _layout(double cell) {
    final state = _c.state;
    final moving = _c.movingToken;
    final groups = <BoardPoint, List<TokenRef>>{};
    final points = <TokenRef, BoardPoint>{};
    for (final p in state.players) {
      for (var i = 0; i < kTokensPerPlayer; i++) {
        final ref = TokenRef(p.color, i);
        final progress = _c.displayProgress(ref);
        final point = BoardLayout.tokenPosition(p.color, i, progress).rotate(widget.quarterTurns);
        points[ref] = point;
        final onPath = progress != kYard && progress != kFinish;
        if (onPath && ref != moving && !_c.isReturning(ref)) {
          (groups[point] ??= []).add(ref);
        }
      }
    }

    // The square the moving token is passing over or landing on. Tokens
    // already standing there step aside, so a token of the same colour is
    // not hidden under the mover and seem to vanish.
    final moverPoint = moving == null ? null : points[moving];

    final placements = <_TokenPlacement>[];
    for (final entry in points.entries) {
      final ref = entry.key;
      final point = entry.value;
      final progress = _c.displayProgress(ref);
      var size = cell * 0.88;
      var offset = Offset.zero;
      if (progress == kYard) size = cell * 1.0;
      if (progress == kFinish) size = cell * 0.58;
      final group = groups[point];
      if (ref != moving && group != null && point == moverPoint) {
        size = cell * 0.66;
        offset = _makeRoomOffset(group.indexOf(ref), group.length) * cell;
      } else if (group != null && group.length > 1) {
        size = cell * 0.66;
        offset = _stackOffset(group.indexOf(ref), group.length) * cell;
      }
      placements.add(_TokenPlacement(ref, Offset(point.x * cell, point.y * cell) + offset, size));
    }

    // Draw order: farther (higher on the board) first, then current player,
    // then returning and moving tokens on top.
    final current = state.isFinished ? null : state.currentPlayer.color;
    int rank(TokenRef r) => r == moving ? 3 : (_c.isReturning(r) ? 2 : (r.color == current ? 1 : 0));
    placements.sort((a, b) {
      final byRank = rank(a.ref).compareTo(rank(b.ref));
      return byRank != 0 ? byRank : a.centre.dy.compareTo(b.centre.dy);
    });
    return placements;
  }

  /// Where tokens on the mover's square move to: far enough out that they
  /// peek past the full-size mover drawn on top of them.
  static Offset _makeRoomOffset(int index, int count) {
    if (count == 1) return const Offset(-0.34, -0.12);
    return _stackOffset(index, count) * 1.7;
  }

  static Offset _stackOffset(int index, int count) {
    const d = 0.2;
    switch (count) {
      case 2:
        return [const Offset(-d, 0), const Offset(d, 0)][index];
      case 3:
        return [const Offset(-d, -0.12), const Offset(d, -0.12), const Offset(0, 0.18)][index];
      default:
        final i = index % 4;
        return Offset(i.isEven ? -d : d, i < 2 ? -d : d);
    }
  }

  /// Where a token visibly appears on screen (centre of the piece).
  Offset _visualCentre(Matrix4 m, _TokenPlacement p) {
    final base = MatrixUtils.transformPoint(m, p.centre);
    if (!_standing) return base;
    return base - Offset(0, p.size * 0.6 * _scaleAt(m, p.centre));
  }

  double _scaleAt(Matrix4 m, Offset point) {
    final s = m.storage;
    final w = s[3] * point.dx + s[7] * point.dy + s[15];
    return (1 - 0.1 * widget.tilt) / w;
  }

  void _handleTap(Offset local, Matrix4 m, List<_TokenPlacement> placements, double cell) {
    final movable = _c.movableTokens;
    if (movable.isEmpty) return;
    _TokenPlacement? best;
    var bestDist = double.infinity;
    for (final p in placements) {
      if (!movable.contains(p.ref)) continue;
      final d = (_visualCentre(m, p) - local).distance / _scaleAt(m, p.centre);
      if (d < bestDist) {
        bestDist = d;
        best = p;
      }
    }
    if (best != null && bestDist <= cell * 1.4) {
      _c.selectToken(best.ref);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final cell = size / BoardLayout.gridSize;
    final colors = {for (final p in _c.state.players) p.color};
    final matrix = LudoBoardView.boardMatrix(size, widget.tilt);
    final tiltAngle = LudoBoardView.maxTilt * widget.tilt;

    final board = Stack(
      clipBehavior: Clip.none,
      children: [
        // Board thickness, visible as an edge below the board.
        Positioned(
          left: 0,
          right: 0,
          top: cell * 0.35,
          height: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFCFC2A2),
              borderRadius: BorderRadius.circular(cell * 0.7),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 22, offset: Offset(0, cell * 0.6)),
              ],
            ),
          ),
        ),
        RepaintBoundary(
          child: CustomPaint(
            size: Size.square(size),
            painter: BoardPainter(rules: _c.state.rules, activeColors: colors, quarterTurns: widget.quarterTurns),
          ),
        ),
        ListenableBuilder(
          listenable: _c,
          builder: (context, _) {
            final placements = _layout(cell);
            final movable = _c.movableTokens;
            final event = _c.lastEvent;
            return SizedBox.square(
              dimension: size,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (_standing) ...[
                    for (final p in placements) _flatShadow(p),
                    for (final p in placements)
                      if (movable.contains(p.ref)) _flatRing(p),
                  ],
                  for (final p in placements) _token(p, movable.contains(p.ref), tiltAngle),
                  if (event != null && event.actor != null && event.kind == GameEventKind.capture)
                    _burstAt(event, placements, cell),
                ],
              ),
            );
          },
        ),
      ],
    );

    return SizedBox.square(
      dimension: size,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => _handleTap(d.localPosition, matrix, _layout(cell), cell),
        child: IgnorePointer(
          child: Transform(transform: matrix, child: board),
        ),
      ),
    );
  }

  Duration _moveDuration(TokenRef ref) => _c.isReturning(ref) ? _c.timings.captureReturn : _c.timings.step * 0.85;
  Curve _moveCurve(TokenRef ref) => _c.isReturning(ref) ? Curves.easeInOutCubic : Curves.easeOut;

  Widget _token(_TokenPlacement p, bool movable, double tiltAngle) {
    final standing = _standing;
    final h = standing ? p.size * 1.5 : p.size;
    Widget token = TokenView(
      color: p.ref.color,
      size: p.size,
      standing: standing,
      hop: _c.hopCount(p.ref),
      hopDuration: _c.timings.step,
      highlight: movable ? _pulse : null,
    );
    if (standing) {
      // Counter-rotate about the base so the pawn stands up off the board.
      token = Transform(alignment: const Alignment(0, 0.72), transform: Matrix4.rotationX(tiltAngle), child: token);
    }
    return AnimatedPositioned(
      key: ValueKey(p.ref),
      left: p.centre.dx - p.size / 2,
      top: standing ? p.centre.dy - h * 0.86 : p.centre.dy - p.size * 0.5,
      width: p.size,
      height: h,
      duration: _moveDuration(p.ref),
      curve: _moveCurve(p.ref),
      child: token,
    );
  }

  Widget _flatShadow(_TokenPlacement p) => AnimatedPositioned(
    key: ValueKey('shadow-${p.ref}'),
    left: p.centre.dx - p.size * 0.45,
    top: p.centre.dy - p.size * 0.45,
    width: p.size * 0.9,
    height: p.size * 0.9,
    duration: _moveDuration(p.ref),
    curve: _moveCurve(p.ref),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [Colors.black.withValues(alpha: 0.4), Colors.black.withValues(alpha: 0)]),
      ),
    ),
  );

  Widget _flatRing(_TokenPlacement p) => Positioned(
    key: ValueKey('ring-${p.ref}'),
    left: p.centre.dx - p.size * 0.75,
    top: p.centre.dy - p.size * 0.75,
    width: p.size * 1.5,
    height: p.size * 1.5,
    child: AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) => Transform.scale(
        scale: 0.85 + 0.25 * _pulse.value,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 1 - 0.5 * _pulse.value),
              width: p.size * 0.12,
            ),
            boxShadow: [BoxShadow(color: p.ref.color.light, blurRadius: p.size * 0.4)],
          ),
        ),
      ),
    ),
  );

  Widget _burstAt(GameEvent event, List<_TokenPlacement> placements, double cell) {
    final at = placements.where((p) => p.ref == event.actor).firstOrNull;
    if (at == null) return const SizedBox.shrink();
    final extent = cell * 3;
    return Positioned(
      left: at.centre.dx - extent / 2,
      top: at.centre.dy - extent / 2,
      width: extent,
      height: extent,
      child: _Burst(key: ValueKey(event.id), color: event.token?.color ?? PlayerColor.red),
    );
  }
}

/// One-shot ring + spark burst played where a capture happened.
class _Burst extends StatefulWidget {
  const _Burst({super.key, required this.color});
  final PlayerColor color;

  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))
    ..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _a,
    builder: (context, _) =>
        _a.isCompleted ? const SizedBox.shrink() : CustomPaint(painter: _BurstPainter(_a.value, widget.color)),
  );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.color);
  final double t;
  final PlayerColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final maxR = size.width / 2;
    final ease = Curves.easeOutCubic.transform(t);
    canvas.drawCircle(
      centre,
      maxR * ease,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = maxR * 0.12 * (1 - t)
        ..color = Colors.white.withValues(alpha: 1 - t),
    );
    final spark = Paint()..color = color.base.withValues(alpha: 1 - t);
    for (var i = 0; i < 10; i++) {
      final a = i * 2 * pi / 10;
      final r = maxR * (0.3 + 0.65 * ease);
      canvas.drawCircle(centre + Offset(cos(a) * r, sin(a) * r), maxR * 0.07 * (1 - t), spark);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
