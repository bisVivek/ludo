import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_offline/core/services/audio_service.dart';
import 'package:ludo_offline/core/services/haptics_service.dart';
import 'package:ludo_offline/core/storage/key_value_store.dart';
import 'package:ludo_offline/ludo/application/game_controller.dart';
import 'package:ludo_offline/ludo/application/game_factory.dart';
import 'package:ludo_offline/ludo/data/game_repository.dart';
import 'package:ludo_offline/ludo/data/stats_repository.dart';
import 'package:ludo_offline/ludo/domain/ai/ludo_ai.dart';
import 'package:ludo_offline/ludo/domain/engine/dice.dart';
import 'package:ludo_offline/ludo/domain/engine/ludo_engine.dart';
import 'package:ludo_offline/ludo/domain/models/game_state.dart';
import 'package:ludo_offline/ludo/domain/models/move.dart';
import 'package:ludo_offline/ludo/domain/models/player.dart';
import 'package:ludo_offline/ludo/domain/models/player_color.dart';

import '../helpers.dart';

const r = PlayerColor.red, y = PlayerColor.yellow, g = PlayerColor.green, b = PlayerColor.blue;
const Y = kYard;

class Harness {
  Harness(GameState initial, Dice dice, {bool autoMove = true}) {
    controller = GameController(
      initial: initial,
      dice: dice,
      ai: LudoAi(random: Random(1)),
      games: games,
      stats: stats,
      audio: audio,
      haptics: HapticsService(enabled: false),
      timings: GameTimings.instant,
      autoMoveSingleOption: autoMove,
      onGameOver: (s) {
        if (!finished.isCompleted) finished.complete(s);
      },
    );
  }

  final store = MemoryStore();
  late final games = GameRepository(store);
  late final stats = StatsRepository(store);
  final audio = SilentAudioService()..enabled = true;
  final finished = Completer<GameState>();
  late final GameController controller;
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  test('a six releases a token automatically and grants another roll', () async {
    final h = Harness(buildState(computers: {y}), ScriptedDice([6, 2]));
    h.controller.start();
    expect(h.controller.canRoll, isTrue);
    await h.controller.rollDice();
    final s = h.controller.state;
    expect(s.playerOf(r).tokens, [0, Y, Y, Y]);
    expect(s.currentPlayer.color, r);
    expect(h.controller.canRoll, isTrue);
    expect(h.controller.displayProgress(const TokenRef(r, 0)), 0);
    expect(h.audio.played, containsAll([Sfx.dice, Sfx.enter]));
  });

  test('the human chooses between tokens, then the computer plays its turn', () async {
    final h = Harness(
      buildState(
        tokens: {
          r: [10, 20, Y, Y],
          y: [Y, Y, Y, Y],
        },
        computers: {y},
      ),
      ScriptedDice([3, 2, 4]),
    );
    h.controller.start();
    await h.controller.rollDice();
    expect(h.controller.awaitingHumanMove, isTrue);
    expect(h.controller.movableTokens, {const TokenRef(r, 0), const TokenRef(r, 1)});
    expect(h.controller.moveFor(const TokenRef(r, 1))!.to, 23);

    expect(await h.controller.selectToken(const TokenRef(r, 2)), isFalse, reason: 'yard token cannot move on 3');
    expect(await h.controller.selectToken(const TokenRef(r, 1)), isTrue);
    // Yellow (computer) rolled 2: no move, so it is red's turn again.
    final s = h.controller.state;
    expect(s.playerOf(r).tokens, [10, 23, Y, Y]);
    expect(s.currentPlayer.color, r);
    expect(s.turnCount, 2);
    expect(h.controller.canRoll, isTrue);
  });

  test('the human cannot act during the computer\'s turn', () async {
    final h = Harness(buildState(current: y, computers: {y}), ScriptedDice([1]));
    expect(h.controller.canRoll, isFalse);
    await h.controller.rollDice();
    expect(h.controller.state.turnCount, 0);
  });

  test('every move is autosaved and restorable', () async {
    final h = Harness(
      buildState(
        tokens: {
          r: [10, 20, Y, Y],
          y: [Y, Y, Y, Y],
        },
        computers: {y},
      ),
      ScriptedDice([3, 2]),
    );
    h.controller.start();
    await h.controller.rollDice();
    await h.controller.saveNow();
    // Pending move is saved, so a restart resumes at the same decision.
    var saved = h.games.load()!;
    expect(saved.phase, GamePhase.awaitingMove);
    expect(saved.diceValue, 3);

    await h.controller.selectToken(const TokenRef(r, 0));
    await h.controller.saveNow();
    saved = h.games.load()!;
    expect(saved.playerOf(r).tokens, [13, 20, Y, Y]);
    expect(saved.phase, GamePhase.awaitingRoll);

    final restored = Harness(saved, ScriptedDice([5]));
    restored.controller.start();
    await restored.controller.rollDice();
    expect(restored.controller.movableTokens.length, 2);
  });

  test('a restored computer turn continues on its own', () async {
    var s = buildState(
      tokens: {
        r: [Y, Y, Y, Y],
        y: [10, Y, Y, Y],
      },
      current: y,
      computers: {y},
    );
    s = LudoEngine.roll(s, 4).state; // computer was mid-decision when the app closed
    final h = Harness(s, ScriptedDice([1]));
    h.controller.start();
    await settle();
    expect(h.controller.state.playerOf(y).tokens.first, 14);
    expect(h.controller.state.currentPlayer.color, r);
  });

  test('pausing halts computer play until resumed', () async {
    final h = Harness(
      buildState(
        tokens: {
          r: [Y, Y, Y, Y],
          y: [10, Y, Y, Y],
        },
        current: y,
        computers: {y},
      ),
      ScriptedDice([4, 1]),
    );
    h.controller.start();
    h.controller.pause();
    await settle();
    expect(h.controller.state.turnCount, 0);
    expect(h.controller.isPaused, isTrue);
    h.controller.resume();
    await settle();
    expect(h.controller.state.playerOf(y).tokens.first, 14);
  });

  test('backgrounding the app saves and pauses play', () async {
    final h = Harness(
      buildState(
        tokens: {
          r: [Y, Y, Y, Y],
          y: [10, Y, Y, Y],
        },
        current: y,
        computers: {y},
      ),
      ScriptedDice([4, 1]),
    );
    h.controller.start();
    h.controller.setBackgrounded(true);
    await settle();
    expect(h.controller.state.turnCount, 0);
    expect(h.games.load(), isNotNull);
    h.controller.setBackgrounded(false);
    await settle();
    expect(h.controller.state.turnCount, greaterThan(0));
  });

  test('three sixes raise an event and pass the turn', () async {
    final h = Harness(
      buildState(
        tokens: {
          r: [5, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
        computers: {y},
      ),
      ScriptedDice([6, 6, 6, 1, 2]),
      autoMove: false,
    );
    h.controller.start();
    await h.controller.rollDice();
    await h.controller.selectToken(const TokenRef(r, 0));
    await h.controller.rollDice();
    await h.controller.selectToken(const TokenRef(r, 0));
    await h.controller.rollDice(); // third six → forfeited, yellow rolls 1, back to red
    expect(h.controller.state.playerOf(r).tokens.first, 17);
    expect(h.controller.lastEvent?.kind, isNot(GameEventKind.bonus));
    expect(h.controller.state.currentPlayer.color, r);
  });

  test('a capture sends the victim home and emits an event', () async {
    final h = Harness(
      buildState(
        tokens: {
          r: [24, Y, Y, Y],
          y: [1, Y, Y, Y],
        },
        computers: {y},
      ),
      ScriptedDice([3, 1]),
    );
    h.controller.start();
    await h.controller.rollDice();
    expect(h.controller.state.playerOf(y).tokens.first, Y);
    expect(h.controller.displayProgress(const TokenRef(y, 0)), Y);
    expect(h.controller.lastEvent!.kind, GameEventKind.capture);
    expect(h.audio.played, contains(Sfx.capture));
    expect(h.controller.canRoll, isTrue, reason: 'capture bonus roll');
  });

  for (final count in [2, 3, 4]) {
    test('$count computer players finish a whole game; stats are recorded', () async {
      final colors = [r, g, y, b].take(count);
      final s = GameFactory.create(
        players: [
          for (final c in colors)
            PlayerSetup(
              color: c,
              name: c.label,
              kind: PlayerKind.computer,
              difficulty: AiDifficulty.values[c.index % 3],
            ),
        ],
        mode: GameMode.vsComputer,
      );
      final h = Harness(s, RandomDice.seeded(count));
      h.controller.start();
      final done = await h.finished.future.timeout(const Duration(seconds: 20));
      expect(done.isFinished, isTrue);
      expect(done.rankings.toSet().length, count);
      expect(h.stats.loadStats().gamesPlayed, 1);
      expect(h.stats.loadHistory().single.participants, hasLength(count));
      expect(h.games.load(), isNull, reason: 'finished games are not resumable');
      h.controller.dispose();
    });
  }

  test('local multiplayer passes turns between humans', () async {
    final h = Harness(
      buildState(
        tokens: {
          r: [Y, Y, Y, Y],
          g: [Y, Y, Y, Y],
          y: [Y, Y, Y, Y],
        },
      ),
      ScriptedDice([2, 3, 4]),
    );
    h.controller.start();
    final order = <PlayerColor>[];
    for (var i = 0; i < 3; i++) {
      order.add(h.controller.state.currentPlayer.color);
      await h.controller.rollDice();
    }
    expect(order, [r, g, y]);
    expect(h.controller.state.currentPlayer.color, r);
  });

  test('disposing mid-game stops the loop without errors', () async {
    final h = Harness(
      GameFactory.create(
        players: const [
          PlayerSetup(color: r, name: 'A', kind: PlayerKind.computer),
          PlayerSetup(color: y, name: 'B', kind: PlayerKind.computer),
        ],
        mode: GameMode.vsComputer,
      ),
      RandomDice.seeded(9),
    );
    h.controller.start();
    h.controller.dispose();
    await settle();
    expect(h.finished.isCompleted, isFalse);
  });
}
