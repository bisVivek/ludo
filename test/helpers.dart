import 'package:ludo_offline/ludo/domain/engine/ludo_engine.dart';
import 'package:ludo_offline/ludo/domain/models/game_state.dart';
import 'package:ludo_offline/ludo/domain/models/ludo_rules.dart';
import 'package:ludo_offline/ludo/domain/models/player.dart';
import 'package:ludo_offline/ludo/domain/models/player_color.dart';

/// Builds a game in a precise position for rule tests.
GameState buildState({
  Map<PlayerColor, List<int>> tokens = const {
    PlayerColor.red: [kYard, kYard, kYard, kYard],
    PlayerColor.yellow: [kYard, kYard, kYard, kYard],
  },
  PlayerColor current = PlayerColor.red,
  LudoRules rules = LudoRules.classic,
  Set<PlayerColor> computers = const {},
  GameMode mode = GameMode.localMultiplayer,
}) {
  final setups = [
    for (final c in tokens.keys)
      PlayerSetup(color: c, name: c.label, kind: computers.contains(c) ? PlayerKind.computer : PlayerKind.human),
  ];
  var state = LudoEngine.newGame(
    id: 'test',
    players: setups,
    rules: rules,
    mode: mode,
    firstPlayer: current,
    now: DateTime(2026, 1, 1),
  );
  for (final entry in tokens.entries) {
    final p = state.playerOf(entry.key);
    state = state.replacePlayer(p.copyWith(tokens: List.unmodifiable(entry.value)));
  }
  return state;
}

/// Rolls [dice] and, if a move is pending, moves [token].
MoveResult rollAndMove(GameState state, int dice, int token) {
  final r = LudoEngine.roll(state, dice);
  return LudoEngine.moveToken(r.state, token);
}
