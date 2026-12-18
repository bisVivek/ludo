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
/// Taps are resolved at board level to the nearest movable token, so pieces
/// stay easy to hit even on small phones where a cell is ~22 px.
class LudoBoardView extends StatefulWidget {
  const LudoBoardView({super.key, required this.controller, required this.size});

  final GameController controller;
  final double size;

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
        final point = BoardLayout.tokenPosition(p.color, i, progress);
        points[ref] = point;
        final onPath = progress != kYard && progress != kFinish;
        if (onPath && ref != moving && !_c.isReturning(ref)) {
          (groups[point] ??= []).add(ref);
        }
      }
    }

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
      if (group != null && group.length > 1) {
        size = cell * 0.66;
        offset = _stackOffset(group.indexOf(ref), group.length) * cell;
      }
      placements.add(_TokenPlacement(ref, Offset(point.x * cell, point.y * cell) + offset, size));
    }

    // Draw order: others, then current player, then the moving token on top.
    final current = state.isFinished ? null : state.currentPlayer.color;
    int rank(TokenRef r) => r == moving ? 3 : (_c.isReturning(r) ? 2 : (r.color == current ? 1 : 0));
    placements.sort((a, b) => rank(a.ref).compareTo(rank(b.ref)));
    return placements;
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

  void _handleTap(Offset local, List<_TokenPlacement> placements, double cell) {
    final movable = _c.movableTokens;
    if (movable.isEmpty) return;
    _TokenPlacement? best;
    var bestDist = double.infinity;
    for (final p in placements) {
      if (!movable.contains(p.ref)) continue;
      final d = (p.centre - local).distance;
      if (d < bestDist) {
        bestDist = d;
        best = p;
      }
    }
    if (best != null && bestDist <= cell * 1.3) {
      _c.selectToken(best.ref);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final cell = size / BoardLayout.gridSize;
    final colors = {for (final p in _c.state.players) p.color};

    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(cell * 0.6),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 24, offset: const Offset(0, 10)),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                size: Size.square(size),
                painter: BoardPainter(rules: _c.state.rules, activeColors: colors),
              ),
            ),
            ListenableBuilder(
              listenable: _c,
              builder: (context, _) {
                final placements = _layout(cell);
                final movable = _c.movableTokens;
                final event = _c.lastEvent;
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTapUp: (d) => _handleTap(d.localPosition, placements, cell),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      SizedBox.square(dimension: size),
                      for (final p in placements)
                        AnimatedPositioned(
                          key: ValueKey(p.ref),
                          left: p.centre.dx - p.size / 2,
                          top: p.centre.dy - p.size * 0.5,
                          width: p.size,
                          height: p.size,
                          duration: _c.isReturning(p.ref) ? _c.timings.captureReturn : _c.timings.step * 0.85,
                          curve: _c.isReturning(p.ref) ? Curves.easeInOutCubic : Curves.easeOut,
                          child: IgnorePointer(
                            child: TokenView(
                              color: p.ref.color,
                              size: p.size,
                              hop: _c.hopCount(p.ref),
                              hopDuration: _c.timings.step,
                              highlight: movable.contains(p.ref) ? _pulse : null,
                            ),
                          ),
                        ),
                      if (event != null && event.actor != null && (event.kind == GameEventKind.capture))
                        _burstAt(event, placements, cell),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _burstAt(GameEvent event, List<_TokenPlacement> placements, double cell) {
    final at = placements.where((p) => p.ref == event.actor).firstOrNull;
    if (at == null) return const SizedBox.shrink();
    final extent = cell * 3;
    return Positioned(
      left: at.centre.dx - extent / 2,
      top: at.centre.dy - extent / 2,
      width: extent,
      height: extent,
      child: IgnorePointer(
        child: _Burst(key: ValueKey(event.id), color: event.token?.color ?? PlayerColor.red),
      ),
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
