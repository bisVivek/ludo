import 'dart:math';

import '../domain/engine/ludo_engine.dart';
import '../domain/models/game_state.dart';
import '../domain/models/ludo_rules.dart';
import '../domain/models/player.dart';

/// Creates new games and rematches.
class GameFactory {
  const GameFactory._();

  static final Random _random = Random();

  static String newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${_random.nextInt(1 << 32).toRadixString(36)}';

  static GameState create({
    required List<PlayerSetup> players,
    required GameMode mode,
    LudoRules rules = LudoRules.classic,
  }) => LudoEngine.newGame(id: newId(), players: players, mode: mode, rules: rules);

  /// Same seats, same rules, fresh board.
  static GameState rematch(GameState previous) => create(
    players: [
      for (final p in previous.players)
        PlayerSetup(color: p.color, name: p.name, kind: p.kind, difficulty: p.difficulty),
    ],
    mode: previous.mode,
    rules: previous.rules,
  );
}
