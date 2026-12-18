import 'dart:math';

import '../board/board_geometry.dart';
import '../models/game_state.dart';
import '../models/move.dart';
import '../models/player.dart';
import '../models/player_color.dart';

/// Tunable weights for move evaluation. Positive values make the AI prefer a
/// feature, negative values make it avoid one.
class AiWeights {
  const AiWeights({
    this.finish = 60,
    this.capture = 50,
    this.capturedProgress = 0.8,
    this.enter = 32,
    this.enterWhenNoneActive = 18,
    this.homeColumn = 26,
    this.safeLanding = 14,
    this.leaveSafety = 9,
    this.danger = 20,
    this.escape = 16,
    this.progress = 1.0,
    this.advanced = 6,
    this.blockade = 10,
    this.pressure = 3,
  });

  final double finish;
  final double capture;
  final double capturedProgress;
  final double enter;
  final double enterWhenNoneActive;
  final double homeColumn;
  final double safeLanding;
  final double leaveSafety;
  final double danger;
  final double escape;
  final double progress;
  final double advanced;
  final double blockade;
  final double pressure;

  static const balanced = AiWeights();

  /// Used by the hard AI: values safety more highly.
  static const cautious = AiWeights(danger: 28, escape: 22, safeLanding: 18, leaveSafety: 12);
}

/// Strategic computer opponent. Scores every legal move with a weighted sum of
/// board features and picks the best, with difficulty-dependent noise.
///
/// Kept separate from both the engine (it only reads [GameState]) and the UI.
class LudoAi {
  LudoAi({Random? random}) : _random = random ?? Random();

  final Random _random;

  Move chooseMove(GameState state, List<Move> moves, {AiDifficulty? difficulty}) {
    if (moves.isEmpty) throw ArgumentError('No moves to choose from');
    final options = _distinct(moves);
    if (options.length == 1) return options.first;

    final level = difficulty ?? state.currentPlayer.difficulty;
    if (level == AiDifficulty.easy && _random.nextDouble() < 0.35) {
      return options[_random.nextInt(options.length)];
    }
    final weights = level == AiDifficulty.hard ? AiWeights.cautious : AiWeights.balanced;
    final noise = switch (level) {
      AiDifficulty.easy => 30.0,
      AiDifficulty.medium => 6.0,
      AiDifficulty.hard => 0.0,
    };

    Move? best;
    var bestScore = double.negativeInfinity;
    for (final m in options) {
      final s = evaluate(state, m, weights: weights) + _random.nextDouble() * noise;
      if (s > bestScore) {
        bestScore = s;
        best = m;
      }
    }
    return best!;
  }

  /// Heuristic value of [move] for the current player (higher is better).
  double evaluate(GameState state, Move move, {AiWeights weights = AiWeights.balanced}) {
    final w = weights;
    final rules = state.rules;
    final color = move.token.color;
    final player = state.playerOf(color);
    final captured = {for (final c in move.captures) c.token};
    var score = 0.0;

    if (move.reachesFinish) score += w.finish;

    for (final c in move.captures) {
      score += w.capture + c.fromProgress * w.capturedProgress;
    }

    if (move.isEntry) {
      score += w.enter;
      final active = player.tokens.where((t) => t >= 0 && t <= kLastTrackProgress).length;
      if (active == 0) score += w.enterWhenNoneActive;
    }

    if (move.entersHomeColumn && !move.reachesFinish) score += w.homeColumn;

    final fromIndex = BoardGeometry.trackIndex(color, move.from);
    final toIndex = BoardGeometry.trackIndex(color, move.to);
    final fromSafe = fromIndex != null && BoardGeometry.isSafeSquare(fromIndex, rules);
    final toSafe = toIndex != null && BoardGeometry.isSafeSquare(toIndex, rules);

    // Escaping a threatened square is worth more for an advanced token.
    if (fromIndex != null && !fromSafe) {
      final t = threatAt(state, color, fromIndex, ignore: captured);
      score += t * w.escape * (1 + move.from / kLastTrackProgress);
    }

    if (toIndex != null) {
      if (toSafe) {
        score += w.safeLanding;
      } else {
        final ownStack = player.tokens.where((t) => t == move.to).length;
        final protectedByBlockade = rules.blockades && ownStack >= 1;
        if (!protectedByBlockade) {
          final t = threatAt(state, color, toIndex, ignore: captured);
          score -= t * w.danger * (1 + move.to / kLastTrackProgress);
        } else {
          score += w.blockade;
        }
      }
      if (fromSafe && !toSafe) score -= w.leaveSafety;
      score += _pressure(state, color, toIndex, captured) * w.pressure;
    }

    final distance = move.isEntry ? 1 : move.to - move.from;
    score += distance * w.progress;
    score += (move.to / kFinish) * w.advanced;
    return score;
  }

  /// Expected number of opponent tokens able to land on [trackIndex] next
  /// turn, each weighted by the chance (1/6) of rolling the needed value.
  double threatAt(GameState state, PlayerColor color, int trackIndex, {Set<TokenRef> ignore = const {}}) {
    var threat = 0.0;
    for (final opp in state.players) {
      if (opp.color == color || opp.finishRank != null) continue;
      for (var i = 0; i < kTokensPerPlayer; i++) {
        if (ignore.contains(TokenRef(opp.color, i))) continue;
        final steps = BoardGeometry.stepsToReach(opp.color, opp.tokens[i], trackIndex);
        if (steps != null && steps <= 6) threat += 1 / 6;
      }
      // A yard token can capture on its own start square by entering.
      if (trackIndex == BoardGeometry.startIndex(opp.color) && !state.rules.safeStartSquares && opp.tokensInYard > 0) {
        threat += state.rules.entryRolls.length / 6;
      }
    }
    return threat;
  }

  /// Opponent tokens within striking range ahead of [trackIndex].
  double _pressure(GameState state, PlayerColor color, int trackIndex, Set<TokenRef> captured) {
    final rel = (trackIndex - BoardGeometry.startIndex(color)) % BoardGeometry.trackLength;
    var count = 0.0;
    for (var d = 1; d <= 6; d++) {
      if (rel + d > kLastTrackProgress) break;
      final idx = (trackIndex + d) % BoardGeometry.trackLength;
      if (BoardGeometry.isSafeSquare(idx, state.rules)) continue;
      for (final opp in state.players) {
        if (opp.color == color) continue;
        for (var i = 0; i < kTokensPerPlayer; i++) {
          if (captured.contains(TokenRef(opp.color, i))) continue;
          if (BoardGeometry.trackIndex(opp.color, opp.tokens[i]) == idx) count += 1;
        }
      }
    }
    return count;
  }

  static List<Move> _distinct(List<Move> moves) {
    final seen = <int>{};
    return [
      for (final m in moves)
        if (seen.add(m.from)) m,
    ];
  }
}
