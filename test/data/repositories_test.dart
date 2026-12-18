import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_offline/core/storage/key_value_store.dart';
import 'package:ludo_offline/ludo/data/game_repository.dart';
import 'package:ludo_offline/ludo/data/settings_repository.dart';
import 'package:ludo_offline/ludo/data/stats_repository.dart';
import 'package:ludo_offline/ludo/domain/engine/ludo_engine.dart';
import 'package:ludo_offline/ludo/domain/models/game_state.dart';
import 'package:ludo_offline/ludo/domain/models/ludo_rules.dart';
import 'package:ludo_offline/ludo/domain/models/player.dart';
import 'package:ludo_offline/ludo/domain/models/player_color.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers.dart';

const r = PlayerColor.red, y = PlayerColor.yellow, g = PlayerColor.green;

GameState finishedGame({String id = 'g1', bool humanWins = true, GameMode mode = GameMode.vsComputer}) {
  final s = buildState(
    tokens: {
      r: [kFinish, kFinish, kFinish, 55],
      y: [kFinish, kFinish, kFinish, 55],
    },
    current: humanWins ? r : y,
    computers: {y},
    mode: mode,
  );
  final done = rollAndMove(s, 1, 3).state;
  return GameState.fromJson({...done.toJson(), 'id': id, 'elapsedMs': 60000});
}

void main() {
  group('GameRepository', () {
    test('saves and restores an unfinished game', () async {
      final store = MemoryStore();
      final repo = GameRepository(store);
      expect(repo.load(), isNull);
      final s = LudoEngine.roll(
        buildState(
          tokens: {
            r: [4, kYard, kYard, kYard],
            y: [kYard, kYard, kYard, kYard],
          },
        ),
        3,
      ).state;
      await repo.save(s);
      final restored = repo.load()!;
      expect(restored.playerOf(r).tokens, [4, kYard, kYard, kYard]);
      expect(restored.phase, GamePhase.awaitingMove);
      expect(repo.hasSave, isTrue);
      await repo.clear();
      expect(repo.hasSave, isFalse);
    });

    test('discards corrupted data instead of crashing', () {
      final store = MemoryStore({'ludo.savedGame': '{not json'});
      final repo = GameRepository(store);
      expect(repo.load(), isNull);
      expect(store.data.containsKey('ludo.savedGame'), isFalse);

      store.data['ludo.savedGame'] = '{"schemaVersion":1,"players":[]}';
      expect(repo.load(), isNull);
    });

    test('saving a finished game clears the save', () async {
      final store = MemoryStore();
      final repo = GameRepository(store);
      await repo.save(buildState());
      await repo.save(finishedGame());
      expect(repo.load(), isNull);
    });

    test('works with the real SharedPreferences backend', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = GameRepository(await SharedPreferencesStore.open());
      await repo.save(
        buildState(
          tokens: {
            r: [7, kYard, kYard, kYard],
            y: [kYard, kYard, kYard, kYard],
          },
        ),
      );
      // A fresh repository (as after an app restart) sees the same game.
      final again = GameRepository(await SharedPreferencesStore.open());
      expect(again.load()!.playerOf(r).tokens.first, 7);
    });
  });

  group('SettingsRepository', () {
    test('defaults, round trip and corrupt fallback', () async {
      final store = MemoryStore();
      final repo = SettingsRepository(store);
      expect(repo.load().soundEnabled, isTrue);
      await repo.save(
        const AppSettings(
          soundEnabled: false,
          speed: GameSpeed.fast,
          playerName: 'Asha',
          difficulty: AiDifficulty.hard,
          rules: LudoRules.casual,
        ),
      );
      final s = repo.load();
      expect(s.soundEnabled, isFalse);
      expect(s.speed, GameSpeed.fast);
      expect(s.playerName, 'Asha');
      expect(s.difficulty, AiDifficulty.hard);
      expect(s.rules, LudoRules.casual);

      store.data['ludo.settings'] = '[1,2,3]';
      expect(repo.load().playerName, 'You');
    });

    test('3D board and avatar round trip; old saves get defaults', () async {
      final store = MemoryStore();
      final repo = SettingsRepository(store);
      final defaults = repo.load();
      expect(defaults.board3d, isFalse);
      expect(defaults.avatarIcon, 0);
      expect(defaults.avatarColor, 0);

      await repo.save(defaults.copyWith(board3d: true, avatarIcon: 4, avatarColor: 6));
      final s = repo.load();
      expect(s.board3d, isTrue);
      expect(s.avatarIcon, 4);
      expect(s.avatarColor, 6);

      // Settings written before these fields existed still load.
      store.data['ludo.settings'] = '{"soundEnabled":false}';
      final legacy = repo.load();
      expect(legacy.soundEnabled, isFalse);
      expect(legacy.board3d, isFalse);
      expect(legacy.avatarIcon, 0);

      // Out-of-range values are clamped rather than crashing the UI.
      store.data['ludo.settings'] = '{"avatarIcon":-5,"avatarColor":1000}';
      expect(repo.load().avatarIcon, 0);
      expect(repo.load().avatarColor, 99);
    });
  });

  group('StatsRepository', () {
    test('records wins, losses, streaks and history', () async {
      final repo = StatsRepository(MemoryStore());
      await repo.recordGame(finishedGame(id: 'a'));
      await repo.recordGame(finishedGame(id: 'b'));
      var stats = await repo.recordGame(finishedGame(id: 'c', humanWins: false));
      expect(stats.gamesPlayed, 3);
      expect(stats.vsComputerWins, 2);
      expect(stats.vsComputerLosses, 1);
      expect(stats.bestStreak, 2);
      expect(stats.currentStreak, 0);
      expect(stats.winRate, closeTo(2 / 3, 1e-9));
      expect(stats.fastestWinMs, 60000);
      expect(stats.players['red']!.played, 3);
      expect(stats.players['red']!.wins, 2);

      final history = repo.loadHistory();
      expect(history.map((m) => m.gameId), ['c', 'b', 'a']);
      expect(history.first.winner.color, y);
      expect(history.first.participants.map((p) => p.rank), [1, 2]);
    });

    test('a game is never counted twice', () async {
      final repo = StatsRepository(MemoryStore());
      await repo.recordGame(finishedGame(id: 'same'));
      final stats = await repo.recordGame(finishedGame(id: 'same'));
      expect(stats.gamesPlayed, 1);
      expect(repo.loadHistory(), hasLength(1));
    });

    test('local multiplayer games do not affect vs-computer record', () async {
      final repo = StatsRepository(MemoryStore());
      final stats = await repo.recordGame(finishedGame(id: 'l', mode: GameMode.localMultiplayer));
      expect(stats.localGames, 1);
      expect(stats.vsComputerGames, 0);
    });

    test('history is capped and stats survive corrupt history', () async {
      final store = MemoryStore();
      final repo = StatsRepository(store);
      for (var i = 0; i < StatsRepository.maxHistory + 5; i++) {
        await repo.recordGame(finishedGame(id: 'g$i'));
      }
      expect(repo.loadHistory(), hasLength(StatsRepository.maxHistory));
      expect(repo.loadStats().gamesPlayed, StatsRepository.maxHistory + 5);
      store.data['ludo.history'] = 'garbage';
      expect(repo.loadHistory(), isEmpty);
      await repo.clear();
      expect(repo.loadStats().gamesPlayed, 0);
    });

    test('refuses to record an unfinished game', () {
      final repo = StatsRepository(MemoryStore());
      expect(() => repo.recordGame(buildState()), throwsArgumentError);
    });
  });

  test('green-only fixtures stay valid', () {
    // Guard: helpers build valid games for any colour pair.
    final s = buildState(
      tokens: {
        g: [kYard, kYard, kYard, kYard],
        y: [kYard, kYard, kYard, kYard],
      },
      current: g,
    );
    expect(s.currentPlayer.color, g);
  });
}
