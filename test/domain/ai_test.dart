import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_offline/ludo/domain/ai/ludo_ai.dart';
import 'package:ludo_offline/ludo/domain/engine/dice.dart';
import 'package:ludo_offline/ludo/domain/engine/ludo_engine.dart';
import 'package:ludo_offline/ludo/domain/models/game_state.dart';
import 'package:ludo_offline/ludo/domain/models/move.dart';
import 'package:ludo_offline/ludo/domain/models/player.dart';
import 'package:ludo_offline/ludo/domain/models/player_color.dart';

import '../helpers.dart';

const r = PlayerColor.red, y = PlayerColor.yellow;
const Y = kYard;

Move pick(GameState s, int dice) {
  final ai = LudoAi(random: Random(1));
  final pending = LudoEngine.roll(s, dice);
  expect(pending.outcome, RollOutcome.awaitingMove);
  return ai.chooseMove(pending.state, pending.moves, difficulty: AiDifficulty.hard);
}

void main() {
  test('captures an opponent when possible', () {
    // Yellow progress 49 = abs 23; red token 0 at 20 + 3 = 23.
    final s = buildState(
      tokens: {
        r: [20, 40, Y, Y],
        y: [49, Y, Y, Y],
      },
    );
    expect(pick(s, 3).token.index, 0);
  });

  test('brings a token home rather than wandering', () {
    final s = buildState(
      tokens: {
        r: [53, 10, Y, Y],
        y: [Y, Y, Y, Y],
      },
    );
    expect(pick(s, 3).reachesFinish, isTrue);
  });

  test('releases a token from the yard on a six', () {
    final s = buildState(
      tokens: {
        r: [30, Y, Y, Y],
        y: [Y, Y, Y, Y],
      },
    );
    expect(pick(s, 6).isEntry, isTrue);
  });

  test('avoids landing right in front of an opponent', () {
    // Yellow progress 47 = abs 21 (star). Red token 1 at 20 + 2 = 22 would be
    // one step ahead of it; token 0 at 10 + 2 = 12 is out of reach.
    final s = buildState(
      tokens: {
        r: [10, 20, Y, Y],
        y: [47, Y, Y, Y],
      },
    );
    expect(pick(s, 2).token.index, 0);
  });

  test('prefers a safe square', () {
    final s = buildState(
      tokens: {
        r: [5, 15, Y, Y],
        y: [Y, Y, Y, Y],
      },
    );
    expect(pick(s, 3).to, 8);
  });

  test('moves a threatened token to safety', () {
    // Yellow at abs 29 (progress 3) threatens red at abs 31 (progress 31).
    // Red token 0 at 31 + 3 = 34 lands on a star; token 1 at 2 + 3 = 5 is idle.
    final s = buildState(
      tokens: {
        r: [31, 2, Y, Y],
        y: [3, Y, Y, Y],
      },
    );
    expect(pick(s, 3).token.index, 0);
  });

  test('threatAt measures reachable opponents', () {
    final ai = LudoAi();
    final s = buildState(
      tokens: {
        r: [10, Y, Y, Y],
        y: [47, 46, Y, Y],
      },
    );
    // Yellow tokens at abs 21 and 20 can both reach abs 23.
    expect(ai.threatAt(s, r, 23), closeTo(2 / 6, 1e-9));
    // Abs 30 is 9+ steps away from both.
    expect(ai.threatAt(s, r, 30), 0);
  });

  test('always returns one of the legal moves at every difficulty', () {
    for (final level in AiDifficulty.values) {
      final ai = LudoAi(random: Random(3));
      final dice = RandomDice.seeded(level.index);
      var s = LudoEngine.newGame(
        id: 'ai',
        players: [for (final c in PlayerColor.values) PlayerSetup(color: c, name: c.label)],
      );
      while (!s.isFinished) {
        final roll = LudoEngine.roll(s, dice.roll());
        s = roll.state;
        if (roll.outcome == RollOutcome.awaitingMove) {
          final m = ai.chooseMove(s, roll.moves, difficulty: level);
          expect(roll.moves.any((x) => x.token == m.token), isTrue);
          s = LudoEngine.applyMove(s, m).state;
        }
      }
      expect(s.isFinished, isTrue);
    }
  });

  test('hard AI clearly beats a random mover', () {
    var wins = 0;
    const games = 120;
    for (var seed = 0; seed < games; seed++) {
      final ai = LudoAi(random: Random(seed));
      final rng = Random(seed + 1000);
      final dice = RandomDice.seeded(seed);
      // Alternate who starts to remove first-move advantage.
      var s = LudoEngine.newGame(
        id: 'duel',
        players: const [
          PlayerSetup(color: r, name: 'AI', kind: PlayerKind.computer),
          PlayerSetup(color: y, name: 'Random', kind: PlayerKind.computer),
        ],
        firstPlayer: seed.isEven ? r : y,
      );
      while (!s.isFinished) {
        final roll = LudoEngine.roll(s, dice.roll());
        s = roll.state;
        if (roll.outcome != RollOutcome.awaitingMove) continue;
        final m = s.currentPlayer.color == r
            ? ai.chooseMove(s, roll.moves, difficulty: AiDifficulty.hard)
            : roll.moves[rng.nextInt(roll.moves.length)];
        s = LudoEngine.applyMove(s, m).state;
      }
      if (s.rankings.first == r) wins++;
    }
    expect(wins / games, greaterThan(0.65), reason: 'won $wins of $games');
  });
}
