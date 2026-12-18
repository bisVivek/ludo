import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_offline/ludo/domain/engine/ludo_engine.dart';
import 'package:ludo_offline/ludo/domain/models/game_state.dart';
import 'package:ludo_offline/ludo/domain/models/ludo_rules.dart';
import 'package:ludo_offline/ludo/domain/models/player.dart';
import 'package:ludo_offline/ludo/domain/models/player_color.dart';

import '../helpers.dart';

GameState roundTrip(GameState s) => GameState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);

void main() {
  test('a game in progress survives a JSON round trip', () {
    final s = LudoEngine.roll(
      buildState(
        tokens: {
          PlayerColor.red: [10, 20, kYard, kFinish],
          PlayerColor.green: [3, kYard, kYard, 52],
          PlayerColor.blue: [kYard, kYard, kYard, kYard],
        },
        computers: {PlayerColor.green},
        rules: LudoRules.casual.copyWith(blockades: true),
        mode: GameMode.vsComputer,
      ),
      4,
    ).state;
    final restored = roundTrip(s);
    expect(restored.phase, GamePhase.awaitingMove);
    expect(restored.diceValue, 4);
    expect(restored.mode, GameMode.vsComputer);
    expect(restored.rules, s.rules);
    expect(restored.currentPlayer.color, PlayerColor.red);
    for (var i = 0; i < s.players.length; i++) {
      expect(restored.players[i].tokens, s.players[i].tokens);
      expect(restored.players[i].kind, s.players[i].kind);
      expect(restored.players[i].name, s.players[i].name);
    }
    // The restored game keeps playing with identical legal moves.
    expect(LudoEngine.legalMoves(restored, 4).map((m) => m.to), LudoEngine.legalMoves(s, 4).map((m) => m.to));
    expect(LudoEngine.moveToken(restored, 0).state.playerOf(PlayerColor.red).tokens[0], 14);
  });

  group('corrupted saves are rejected', () {
    Map<String, dynamic> valid() => jsonDecode(jsonEncode(buildState().toJson())) as Map<String, dynamic>;

    final corruptions = <String, void Function(Map<String, dynamic>)>{
      'future version': (j) => j['schemaVersion'] = 999,
      'missing version': (j) => j.remove('schemaVersion'),
      'one player': (j) => (j['players'] as List).removeLast(),
      'bad current index': (j) => j['currentIndex'] = 7,
      'unknown phase': (j) => j['phase'] = 'dancing',
      'move pending without dice': (j) {
        j['phase'] = 'awaitingMove';
        j['diceValue'] = null;
      },
      'dice out of range': (j) => j['diceValue'] = 9,
      'token out of range': (j) => ((j['players'] as List)[0] as Map)['tokens'] = [1, 2, 3, 99],
      'too few tokens': (j) => ((j['players'] as List)[0] as Map)['tokens'] = [1, 2],
      'unknown colour': (j) => ((j['players'] as List)[0] as Map)['color'] = 'purple',
      'duplicate colours': (j) =>
          ((j['players'] as List)[1] as Map)['color'] = ((j['players'] as List)[0] as Map)['color'],
      'wrong type': (j) => j['players'] = 'nope',
      'bad date': (j) => j['startedAt'] = 'yesterday',
    };

    corruptions.forEach((name, corrupt) {
      test(name, () {
        final json = valid();
        corrupt(json);
        expect(() => GameState.fromJson(json), throwsA(anything));
      });
    });
  });

  test('rules default missing fields for forward compatibility', () {
    final rules = LudoRules.fromJson({'blockades': true});
    expect(rules.blockades, isTrue);
    expect(rules.entryRolls, {6});
    expect(rules.maxConsecutiveSixes, 3);
  });
}
