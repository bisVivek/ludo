import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_offline/ludo/domain/board/board_geometry.dart';
import 'package:ludo_offline/ludo/domain/engine/dice.dart';
import 'package:ludo_offline/ludo/domain/engine/ludo_engine.dart';
import 'package:ludo_offline/ludo/domain/models/game_state.dart';
import 'package:ludo_offline/ludo/domain/models/ludo_rules.dart';
import 'package:ludo_offline/ludo/domain/models/player.dart';
import 'package:ludo_offline/ludo/domain/models/player_color.dart';

import '../helpers.dart';

const r = PlayerColor.red, g = PlayerColor.green, y = PlayerColor.yellow, b = PlayerColor.blue;
const Y = kYard, F = kFinish;

void main() {
  group('new game', () {
    test('every token starts in its yard and red plays first', () {
      final s = LudoEngine.newGame(
        id: 'x',
        players: [
          const PlayerSetup(color: y, name: 'Y'),
          const PlayerSetup(color: r, name: 'R'),
        ],
      );
      expect(s.players.map((p) => p.color), [r, y], reason: 'clockwise turn order');
      expect(s.currentPlayer.color, r);
      expect(s.phase, GamePhase.awaitingRoll);
      for (final p in s.players) {
        expect(p.tokens, [Y, Y, Y, Y]);
      }
    });

    test('rejects bad player configurations', () {
      expect(
        () => LudoEngine.newGame(
          id: 'x',
          players: [const PlayerSetup(color: r, name: 'a')],
        ),
        throwsArgumentError,
      );
      expect(
        () => LudoEngine.newGame(
          id: 'x',
          players: [
            const PlayerSetup(color: r, name: 'a'),
            const PlayerSetup(color: r, name: 'b'),
          ],
        ),
        throwsArgumentError,
      );
    });
  });

  group('entering the board', () {
    test('a six is required to leave the yard', () {
      final s = buildState();
      for (var d = 1; d <= 5; d++) {
        expect(LudoEngine.legalMoves(s, d), isEmpty, reason: 'dice $d');
      }
      final moves = LudoEngine.legalMoves(s, 6);
      expect(moves, hasLength(4));
      expect(moves.every((m) => m.isEntry && m.to == 0), isTrue);
      expect(LudoEngine.distinctMoves(moves), hasLength(1));
    });

    test('no moves passes the turn to the next player', () {
      final res = LudoEngine.roll(buildState(), 3);
      expect(res.outcome, RollOutcome.noMoves);
      expect(res.state.currentPlayer.color, y);
      expect(res.state.phase, GamePhase.awaitingRoll);
    });

    test('entry lands on the start square and grants another roll', () {
      final res = rollAndMove(buildState(), 6, 0);
      expect(res.state.playerOf(r).tokens, [0, Y, Y, Y]);
      expect(res.extraTurn, isTrue);
      expect(res.state.currentPlayer.color, r);
    });

    test('casual rules let a 1 release a token', () {
      final s = buildState(rules: LudoRules.casual);
      expect(LudoEngine.legalMoves(s, 1), hasLength(4));
    });
  });

  group('movement', () {
    test('tokens advance by the dice value', () {
      final s = buildState(
        tokens: {
          r: [10, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
      );
      final res = rollAndMove(s, 4, 0);
      expect(res.state.playerOf(r).tokens[0], 14);
      expect(res.extraTurn, isFalse);
      expect(res.state.currentPlayer.color, y);
    });

    test('cannot move a token that is not legal', () {
      final s = LudoEngine.roll(
        buildState(
          tokens: {
            r: [10, Y, Y, Y],
            y: [Y, Y, Y, Y],
          },
        ),
        4,
      ).state;
      expect(() => LudoEngine.moveToken(s, 1), throwsArgumentError);
    });

    test('cannot roll while a move is pending or move without a roll', () {
      final s = buildState(
        tokens: {
          r: [10, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
      );
      expect(() => LudoEngine.moveToken(s, 0), throwsStateError);
      final pending = LudoEngine.roll(s, 2).state;
      expect(() => LudoEngine.roll(pending, 2), throwsStateError);
    });

    test('rejects invalid dice values', () {
      expect(() => LudoEngine.legalMoves(buildState(), 0), throwsArgumentError);
      expect(() => LudoEngine.roll(buildState(), 7), throwsArgumentError);
    });

    test('a token travels from the track into its own home column', () {
      final s = buildState(
        tokens: {
          r: [48, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
      );
      final move = LudoEngine.legalMoves(s, 5).single;
      expect(move.to, 53);
      expect(move.entersHomeColumn, isTrue);
      expect(move.path, [49, 50, 51, 52, 53]);
    });

    test('green wraps around the track index while progress stays relative', () {
      final s = buildState(
        tokens: {
          g: [37, Y, Y, Y],
          r: [Y, Y, Y, Y],
        },
        current: g,
      );
      final res = rollAndMove(s, 3, 0);
      expect(res.state.playerOf(g).tokens[0], 40);
    });
  });

  group('sixes and extra turns', () {
    test('a six grants another roll after moving', () {
      final s = buildState(
        tokens: {
          r: [5, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
      );
      final res = rollAndMove(s, 6, 0);
      expect(res.extraTurn, isTrue);
      expect(res.state.currentPlayer.color, r);
      expect(res.state.consecutiveSixes, 1);
    });

    test('a six with no legal move still rolls again', () {
      final s = buildState(
        tokens: {
          r: [53, F, F, F],
          y: [Y, Y, Y, Y],
        },
      );
      final res = LudoEngine.roll(s, 6);
      expect(res.outcome, RollOutcome.noMoves);
      expect(res.state.currentPlayer.color, r);
    });

    test('three sixes in a row forfeit the turn', () {
      var s = buildState(
        tokens: {
          r: [5, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
      );
      s = rollAndMove(s, 6, 0).state;
      s = rollAndMove(s, 6, 0).state;
      expect(s.consecutiveSixes, 2);
      final res = LudoEngine.roll(s, 6);
      expect(res.outcome, RollOutcome.forfeitedSixes);
      expect(res.state.currentPlayer.color, y);
      expect(res.state.consecutiveSixes, 0);
      expect(res.state.playerOf(r).tokens[0], 17, reason: 'third six is not played');
    });

    test('a non-six breaks the six streak', () {
      var s = buildState(
        tokens: {
          r: [5, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
      );
      s = rollAndMove(s, 6, 0).state;
      expect(s.consecutiveSixes, 1);
      final res = LudoEngine.roll(s, 2);
      expect(res.state.consecutiveSixes, 0);
    });

    test('rule variant without the three-sixes penalty', () {
      var s = buildState(
        tokens: {
          r: [5, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
        rules: LudoRules.classic.copyWith(maxConsecutiveSixes: 0),
      );
      for (var i = 0; i < 4; i++) {
        s = rollAndMove(s, 6, 0).state;
      }
      expect(s.playerOf(r).tokens[0], 29);
      expect(s.currentPlayer.color, r);
    });

    test('rule variant without extra turn on six', () {
      final s = buildState(
        tokens: {
          r: [5, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
        rules: LudoRules.classic.copyWith(extraTurnOnSix: false),
      );
      final res = rollAndMove(s, 6, 0);
      expect(res.extraTurn, isFalse);
      expect(res.state.currentPlayer.color, y);
    });
  });

  group('captures and safe squares', () {
    test('landing on an opponent sends it home and grants a roll', () {
      // Yellow progress 1 is abs 27; red progress 27 is abs 27.
      final s = buildState(
        tokens: {
          r: [24, Y, Y, Y],
          y: [1, Y, Y, Y],
        },
      );
      final move = LudoEngine.legalMoves(s, 3).single;
      expect(move.isCapture, isTrue);
      final res = LudoEngine.applyMove(LudoEngine.roll(s, 3).state, move);
      expect(res.state.playerOf(y).tokens[0], Y);
      expect(res.state.playerOf(r).captures, 1);
      expect(res.state.playerOf(y).timesCaptured, 1);
      expect(res.extraTurn, isTrue);
      expect(res.state.currentPlayer.color, r);
    });

    test('no capture on a star square', () {
      // Abs 34 is a star; yellow progress 8 = abs 34, red progress 34 = abs 34.
      final s = buildState(
        tokens: {
          r: [30, Y, Y, Y],
          y: [8, Y, Y, Y],
        },
      );
      final res = rollAndMove(s, 4, 0);
      expect(res.move.isCapture, isFalse);
      expect(res.state.playerOf(y).tokens[0], 8);
      expect(res.state.playerOf(r).tokens[0], 34);
    });

    test('no capture on a start square', () {
      // Yellow start = abs 26 = red progress 26.
      final s = buildState(
        tokens: {
          r: [22, Y, Y, Y],
          y: [0, Y, Y, Y],
        },
      );
      final res = rollAndMove(s, 4, 0);
      expect(res.move.isCapture, isFalse);
      expect(res.state.playerOf(y).tokens[0], 0);
    });

    test('star squares become capturable when the rule is off', () {
      final s = buildState(
        tokens: {
          r: [30, Y, Y, Y],
          y: [8, Y, Y, Y],
        },
        rules: LudoRules.classic.copyWith(safeStarSquares: false),
      );
      expect(LudoEngine.legalMoves(s, 4).single.isCapture, isTrue);
    });

    test('own tokens can share a square', () {
      final s = buildState(
        tokens: {
          r: [10, 7, Y, Y],
          y: [Y, Y, Y, Y],
        },
      );
      final res = rollAndMove(s, 3, 1);
      expect(res.state.playerOf(r).tokens, [10, 10, Y, Y]);
      expect(res.move.isCapture, isFalse);
      expect(res.state.playerOf(r).captures, 0);
    });

    test('a token passes over its own tokens, even an own pair under blockade rules', () {
      final s = buildState(
        tokens: {
          r: [10, 10, 7, Y],
          y: [Y, Y, Y, Y],
        },
        rules: LudoRules.classic.copyWith(blockades: true),
      );
      final moves = LudoEngine.legalMoves(s, 5);
      expect(moves.map((m) => m.token.index), containsAll([0, 1, 2]));
      final res = rollAndMove(s, 5, 2);
      expect(res.state.playerOf(r).tokens, [10, 10, 12, Y]);
      expect(res.move.isCapture, isFalse);
    });

    test('tokens in the home column cannot be captured', () {
      final s = buildState(
        tokens: {
          r: [52, Y, Y, Y],
          y: [20, Y, Y, Y],
        },
      );
      // Nothing yellow can do reaches red's home column.
      expect(LudoEngine.legalMoves(s.copyWith(currentIndex: 1), 6).every((m) => !m.isCapture), isTrue);
    });

    test('blockades stop opponents from passing when enabled', () {
      // Yellow has two tokens on abs 30 (yellow progress 4). Red at progress 28.
      final rules = LudoRules.classic.copyWith(blockades: true);
      final s = buildState(
        tokens: {
          r: [28, Y, Y, Y],
          y: [4, 4, Y, Y],
        },
        rules: rules,
      );
      expect(LudoEngine.legalMoves(s, 1), hasLength(1)); // to 29
      expect(LudoEngine.legalMoves(s, 2), isEmpty); // lands on blockade
      expect(LudoEngine.legalMoves(s, 5), isEmpty); // passes blockade
      final off = buildState(
        tokens: {
          r: [28, Y, Y, Y],
          y: [4, 4, Y, Y],
        },
      );
      final capture = LudoEngine.legalMoves(off, 2).single;
      expect(capture.captures, hasLength(2), reason: 'no blockades → both captured');
    });
  });

  group('home path and finishing', () {
    test('an exact roll is needed to finish', () {
      final s = buildState(
        tokens: {
          r: [53, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
      );
      expect(LudoEngine.legalMoves(s, 4), isEmpty);
      expect(LudoEngine.legalMoves(s, 3).single.reachesFinish, isTrue);
      expect(LudoEngine.legalMoves(s, 2).single.to, 55);
    });

    test('overshoot finishes when exact roll is not required', () {
      final s = buildState(
        tokens: {
          r: [53, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
        rules: LudoRules.classic.copyWith(exactRollToFinish: false),
      );
      expect(LudoEngine.legalMoves(s, 5).single.to, F);
    });

    test('finished tokens never move again', () {
      final s = buildState(
        tokens: {
          r: [F, 10, Y, Y],
          y: [Y, Y, Y, Y],
        },
      );
      expect(LudoEngine.legalMoves(s, 2).map((m) => m.token.index), [1]);
    });

    test('reaching home grants another roll', () {
      final s = buildState(
        tokens: {
          r: [54, 10, Y, Y],
          y: [Y, Y, Y, Y],
        },
      );
      final res = rollAndMove(s, 2, 0);
      expect(res.move.reachesFinish, isTrue);
      expect(res.extraTurn, isTrue);
      expect(res.state.currentPlayer.color, r);
    });
  });

  group('winning', () {
    test('two-player game ends when one player brings all tokens home', () {
      final s = buildState(
        tokens: {
          r: [F, F, F, 55],
          y: [20, Y, Y, Y],
        },
      );
      final res = rollAndMove(s, 1, 3);
      expect(res.playerFinished, r);
      expect(res.gameOver, isTrue);
      expect(res.state.phase, GamePhase.finished);
      expect(res.state.rankings, [r, y]);
      expect(res.state.playerOf(r).finishRank, 1);
      expect(res.state.playerOf(y).finishRank, 2);
      expect(LudoEngine.legalMoves(res.state, 6), isEmpty);
    });

    test('four-player game continues for remaining placements', () {
      final s = buildState(
        tokens: {
          r: [F, F, F, 55],
          g: [10, Y, Y, Y],
          y: [20, Y, Y, Y],
          b: [30, 5, Y, Y],
        },
      );
      final res = rollAndMove(s, 1, 3);
      expect(res.gameOver, isFalse);
      expect(res.extraTurn, isFalse, reason: 'a finished player passes the turn');
      expect(res.state.currentPlayer.color, g);
      expect(res.state.rankings, [r]);
    });

    test('finished players are skipped in turn order', () {
      var s = buildState(
        tokens: {
          r: [F, F, F, F],
          g: [10, Y, Y, Y],
          y: [20, Y, Y, Y],
        },
        current: y,
      );
      s = s.replacePlayer(s.playerOf(r).copyWith(finishRank: 1)).copyWith(rankings: [r]);
      final res = rollAndMove(s, 2, 0);
      expect(res.state.currentPlayer.color, g);
    });

    test('ending at first winner ranks the rest by progress', () {
      final s = buildState(
        tokens: {
          r: [F, F, F, 55],
          g: [10, Y, Y, Y],
          y: [40, 30, Y, Y],
        },
        rules: LudoRules.classic.copyWith(playForAllPlacements: false),
      );
      final res = rollAndMove(s, 1, 3);
      expect(res.gameOver, isTrue);
      expect(res.state.rankings, [r, y, g]);
    });

    test('game ends once only computers remain', () {
      final s = buildState(
        tokens: {
          r: [F, F, F, 55],
          g: [10, Y, Y, Y],
          y: [40, Y, Y, Y],
        },
        computers: {g, y},
        mode: GameMode.vsComputer,
      );
      final res = rollAndMove(s, 1, 3);
      expect(res.gameOver, isTrue);
      expect(res.state.rankings, [r, y, g]);
    });
  });

  group('multiplayer turn management', () {
    for (final colors in [
      [r, y],
      [r, g, y],
      [r, g, y, b],
      [g, b],
      [r, g, b],
    ]) {
      test('turns rotate clockwise through ${colors.map((c) => c.label).join(', ')}', () {
        var s = buildState(
          tokens: {
            for (final c in colors) c: [Y, Y, Y, Y],
          },
          current: colors.first,
        );
        final seen = <PlayerColor>[];
        for (var i = 0; i < colors.length * 2; i++) {
          seen.add(s.currentPlayer.color);
          s = LudoEngine.roll(s, 2).state; // nobody can move on a 2
        }
        expect(seen, [...colors, ...colors]);
      });
    }

    test('full simulated games always terminate with valid standings', () {
      for (var seed = 0; seed < 40; seed++) {
        final count = 2 + seed % 3;
        final colors = PlayerColor.values.take(count).toList();
        var s = LudoEngine.newGame(
          id: 'sim$seed',
          players: [for (final c in colors) PlayerSetup(color: c, name: c.label)],
        );
        final dice = RandomDice.seeded(seed);
        var steps = 0;
        while (!s.isFinished) {
          final roll = LudoEngine.roll(s, dice.roll());
          s = roll.state;
          if (roll.outcome == RollOutcome.awaitingMove) {
            s = LudoEngine.applyMove(s, roll.moves.first).state;
          }
          // Invariant: no two colours ever share an unsafe track square.
          for (var sq = 0; sq < BoardGeometry.trackLength; sq++) {
            if (BoardGeometry.isSafeSquare(sq, s.rules)) continue;
            final colorsHere = LudoEngine.tokensOnTrack(s, sq).map((t) => t.color).toSet();
            expect(colorsHere.length, lessThanOrEqualTo(1), reason: 'square $sq');
          }
          expect(steps++, lessThan(20000));
        }
        expect(s.rankings.toSet().length, count);
        expect(s.players.every((p) => p.finishRank != null), isTrue);
        expect(s.playerOf(s.rankings.first).hasFinished, isTrue);
      }
    });
  });
}
