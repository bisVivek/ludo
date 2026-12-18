import '../board/board_geometry.dart';
import '../models/game_state.dart';
import '../models/ludo_rules.dart';
import '../models/move.dart';
import '../models/player.dart';
import '../models/player_color.dart';

enum RollOutcome {
  /// The player must now pick one of [RollResult.moves].
  awaitingMove,

  /// Nothing can move; the turn has already advanced (or, for a six, the same
  /// player rolls again).
  noMoves,

  /// Too many sixes in a row; the turn was forfeited.
  forfeitedSixes,
}

class RollResult {
  const RollResult({required this.state, required this.value, required this.outcome, this.moves = const []});

  final GameState state;
  final int value;
  final RollOutcome outcome;
  final List<Move> moves;
}

class MoveResult {
  const MoveResult({required this.state, required this.move, required this.extraTurn, this.playerFinished});

  final GameState state;
  final Move move;
  final bool extraTurn;

  /// Set when this move brought the mover's last token home.
  final PlayerColor? playerFinished;

  bool get gameOver => state.isFinished;
}

/// The complete, deterministic Ludo rules engine.
///
/// Every function is pure: it takes a [GameState] and returns a new one.
/// Randomness lives in [Dice]; the engine only ever receives dice values.
class LudoEngine {
  const LudoEngine._();

  static GameState newGame({
    required String id,
    required List<PlayerSetup> players,
    GameMode mode = GameMode.localMultiplayer,
    LudoRules rules = LudoRules.classic,
    PlayerColor? firstPlayer,
    DateTime? now,
  }) {
    if (players.length < 2 || players.length > 4) {
      throw ArgumentError('Ludo needs 2–4 players, got ${players.length}');
    }
    if (players.map((p) => p.color).toSet().length != players.length) {
      throw ArgumentError('Each player needs a different colour');
    }
    final ordered = [...players]..sort((a, b) => a.color.index.compareTo(b.color.index));
    final list = List<LudoPlayer>.unmodifiable(ordered.map(LudoPlayer.fromSetup));
    var current = 0;
    if (firstPlayer != null) {
      current = list.indexWhere((p) => p.color == firstPlayer);
      if (current < 0) throw ArgumentError('$firstPlayer is not playing');
    }
    return GameState(
      id: id,
      mode: mode,
      rules: rules,
      players: list,
      currentIndex: current,
      phase: GamePhase.awaitingRoll,
      startedAt: now ?? DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // Queries
  // ---------------------------------------------------------------------------

  /// All legal moves for the current player with [dice].
  static List<Move> legalMoves(GameState state, int dice) {
    _checkDice(dice);
    if (state.isFinished) return const [];
    final player = state.currentPlayer;
    final rules = state.rules;
    final moves = <Move>[];
    for (var i = 0; i < kTokensPerPlayer; i++) {
      final from = player.tokens[i];
      if (from == kFinish) continue;
      int to;
      if (from == kYard) {
        if (!rules.entryRolls.contains(dice)) continue;
        to = 0;
      } else {
        to = from + dice;
        if (to > kFinish) {
          if (rules.exactRollToFinish) continue;
          to = kFinish;
        }
      }
      if (rules.blockades && _isBlocked(state, player.color, from, to)) continue;
      moves.add(
        Move(
          token: TokenRef(player.color, i),
          from: from,
          to: to,
          dice: dice,
          captures: _capturesAt(state, player.color, to),
        ),
      );
    }
    return moves;
  }

  /// Moves that differ in outcome. Tokens sharing a square (e.g. all in the
  /// yard) produce identical moves; this keeps one of each.
  static List<Move> distinctMoves(List<Move> moves) {
    final seen = <int>{};
    return [
      for (final m in moves)
        if (seen.add(m.from)) m,
    ];
  }

  /// Opponent tokens standing on absolute track square [trackIndex].
  static List<TokenRef> tokensOnTrack(GameState state, int trackIndex, {PlayerColor? except}) {
    final result = <TokenRef>[];
    for (final p in state.players) {
      if (p.color == except) continue;
      for (var i = 0; i < kTokensPerPlayer; i++) {
        if (BoardGeometry.trackIndex(p.color, p.tokens[i]) == trackIndex) {
          result.add(TokenRef(p.color, i));
        }
      }
    }
    return result;
  }

  /// Whether an opponent of [color] holds a blockade (2+ tokens) on [trackIndex].
  static bool hasOpponentBlockade(GameState state, PlayerColor color, int trackIndex) {
    final counts = <PlayerColor, int>{};
    for (final t in tokensOnTrack(state, trackIndex, except: color)) {
      counts[t.color] = (counts[t.color] ?? 0) + 1;
    }
    return counts.values.any((c) => c >= 2);
  }

  // ---------------------------------------------------------------------------
  // Transitions
  // ---------------------------------------------------------------------------

  /// Applies a dice roll for the current player.
  static RollResult roll(GameState state, int dice) {
    _checkDice(dice);
    if (state.phase != GamePhase.awaitingRoll) {
      throw StateError('Cannot roll during ${state.phase}');
    }
    final rules = state.rules;
    final player = state.currentPlayer;
    final sixes = dice == 6 ? state.consecutiveSixes + 1 : 0;
    var next = state
        .replacePlayer(dice == 6 ? player.copyWith(sixesRolled: player.sixesRolled + 1) : player)
        .copyWith(diceValue: () => dice, consecutiveSixes: sixes, turnCount: state.turnCount + 1);

    if (rules.maxConsecutiveSixes > 0 && sixes >= rules.maxConsecutiveSixes) {
      return RollResult(state: _passTurn(next), value: dice, outcome: RollOutcome.forfeitedSixes);
    }

    final moves = legalMoves(next, dice);
    if (moves.isEmpty) {
      final rollAgain = dice == 6 && rules.extraTurnOnSix;
      next = rollAgain ? next.copyWith(phase: GamePhase.awaitingRoll) : _passTurn(next);
      return RollResult(state: next, value: dice, outcome: RollOutcome.noMoves);
    }
    return RollResult(
      state: next.copyWith(phase: GamePhase.awaitingMove),
      value: dice,
      outcome: RollOutcome.awaitingMove,
      moves: moves,
    );
  }

  /// Moves token [tokenIndex] of the current player using the pending roll.
  static MoveResult moveToken(GameState state, int tokenIndex) {
    final dice = state.diceValue;
    if (state.phase != GamePhase.awaitingMove || dice == null) {
      throw StateError('No roll is waiting for a move');
    }
    final move = legalMoves(state, dice).where((m) => m.token.index == tokenIndex).firstOrNull;
    if (move == null) {
      throw ArgumentError('Token $tokenIndex cannot move $dice');
    }
    return _apply(state, move);
  }

  /// Applies [move], which must be one of the current legal moves.
  static MoveResult applyMove(GameState state, Move move) {
    if (move.token.color != state.currentPlayer.color) {
      throw ArgumentError('It is not ${move.token.color.label}\'s turn');
    }
    if (move.dice != state.diceValue) {
      throw ArgumentError('Move was computed for a different roll');
    }
    return moveToken(state, move.token.index);
  }

  static MoveResult _apply(GameState state, Move move) {
    final rules = state.rules;
    var mover = state.currentPlayer.withToken(move.token.index, move.to);
    mover = mover.copyWith(captures: mover.captures + move.captures.length);
    var next = state.replacePlayer(mover);

    for (final c in move.captures) {
      final victim = next.playerOf(c.token.color);
      next = next.replacePlayer(
        victim.withToken(c.token.index, kYard).copyWith(timesCaptured: victim.timesCaptured + 1),
      );
    }

    PlayerColor? finished;
    if (mover.hasFinished && mover.finishRank == null) {
      finished = mover.color;
      final rankings = [...next.rankings, mover.color];
      next = next
          .replacePlayer(mover.copyWith(finishRank: rankings.length))
          .copyWith(rankings: List.unmodifiable(rankings));
    }

    if (_isGameOver(next, justFinished: finished != null)) {
      return MoveResult(state: _finalise(next), move: move, extraTurn: false, playerFinished: finished);
    }

    final extraTurn =
        finished == null &&
        ((move.dice == 6 && rules.extraTurnOnSix) ||
            (move.isCapture && rules.extraTurnOnCapture) ||
            (move.reachesFinish && rules.extraTurnOnHome));

    next = extraTurn ? next.copyWith(phase: GamePhase.awaitingRoll) : _passTurn(next);
    return MoveResult(state: next, move: move, extraTurn: extraTurn, playerFinished: finished);
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  static void _checkDice(int dice) {
    if (dice < 1 || dice > 6) throw ArgumentError.value(dice, 'dice', 'must be 1..6');
  }

  static List<Capture> _capturesAt(GameState state, PlayerColor color, int to) {
    final index = BoardGeometry.trackIndex(color, to);
    if (index == null || BoardGeometry.isSafeSquare(index, state.rules)) return const [];
    return [
      for (final t in tokensOnTrack(state, index, except: color))
        Capture(token: t, fromProgress: state.playerOf(t.color).tokens[t.index]),
    ];
  }

  static bool _isBlocked(GameState state, PlayerColor color, int from, int to) {
    final first = from == kYard ? 0 : from + 1;
    for (var p = first; p <= to && p <= kLastTrackProgress; p++) {
      if (hasOpponentBlockade(state, color, BoardGeometry.trackIndex(color, p)!)) return true;
    }
    return false;
  }

  static GameState _passTurn(GameState state) {
    final n = state.players.length;
    for (var step = 1; step <= n; step++) {
      final idx = (state.currentIndex + step) % n;
      if (state.players[idx].finishRank == null) {
        return state.copyWith(currentIndex: idx, phase: GamePhase.awaitingRoll, consecutiveSixes: 0);
      }
    }
    return _finalise(state);
  }

  static bool _isGameOver(GameState state, {required bool justFinished}) {
    final unfinished = state.players.where((p) => p.finishRank == null).toList();
    if (unfinished.length <= 1) return true;
    if (justFinished && !state.rules.playForAllPlacements) return true;
    if (state.rules.endWhenOnlyComputersRemain && state.hasHumans && unfinished.every((p) => p.isComputer)) {
      return true;
    }
    return false;
  }

  /// Ends the game, ranking any unfinished players by how far they got.
  static GameState _finalise(GameState state) {
    final rankings = [...state.rankings];
    final remaining = state.players.where((p) => p.finishRank == null).toList()
      ..sort((a, b) {
        final byHome = b.tokensHome.compareTo(a.tokensHome);
        return byHome != 0 ? byHome : b.totalProgress.compareTo(a.totalProgress);
      });
    var next = state;
    for (final p in remaining) {
      rankings.add(p.color);
      next = next.replacePlayer(p.copyWith(finishRank: rankings.length));
    }
    return next.copyWith(rankings: List.unmodifiable(rankings), phase: GamePhase.finished);
  }
}
