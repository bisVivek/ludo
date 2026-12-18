import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_offline/app.dart';
import 'package:ludo_offline/app_scope.dart';
import 'package:ludo_offline/core/services/audio_service.dart';
import 'package:ludo_offline/core/services/haptics_service.dart';
import 'package:ludo_offline/core/storage/key_value_store.dart';
import 'package:ludo_offline/core/theme/app_theme.dart';
import 'package:ludo_offline/ludo/domain/ai/ludo_ai.dart';
import 'package:ludo_offline/ludo/domain/engine/dice.dart';
import 'package:ludo_offline/ludo/domain/models/game_state.dart';
import 'package:ludo_offline/ludo/domain/models/player.dart';
import 'package:ludo_offline/ludo/domain/models/player_color.dart';
import 'package:ludo_offline/ludo/presentation/screens/game_screen.dart';
import 'package:ludo_offline/ludo/presentation/screens/result_screen.dart';
import 'package:ludo_offline/ludo/presentation/screens/stats_screen.dart';
import 'package:ludo_offline/ludo/presentation/widgets/ludo_board_view.dart';

import '../helpers.dart';

AppServices services({KeyValueStore? store, List<int> dice = const [3]}) => AppServices(
  store: store ?? MemoryStore(),
  audio: SilentAudioService(),
  haptics: HapticsService(enabled: false),
  createDice: () => ScriptedDice(dice),
  createAi: () => LudoAi(random: Random(1)),
);

Widget host(AppServices s, Widget child) => AppScope(
  services: s,
  child: MaterialApp(theme: buildAppTheme(), home: child),
);

Future<void> setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Unmounts everything and lets pending game timers drain.
Future<void> teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

GameState midGame() => buildState(
  tokens: {
    PlayerColor.red: [kYard, 5, 5, kFinish],
    PlayerColor.green: [12, 53, kYard, kYard],
    PlayerColor.yellow: [kYard, kYard, 30, 30],
    PlayerColor.blue: [0, kFinish, kFinish, 44],
  },
  computers: {PlayerColor.green, PlayerColor.yellow, PlayerColor.blue},
  mode: GameMode.vsComputer,
);

void main() {
  testWidgets('home → setup → game → save & exit → continue', (tester) async {
    await setSize(tester, const Size(412, 915));
    final s = services(dice: [2]);
    await tester.pumpWidget(LudoApp(services: s));
    await tester.pumpAndSettle();

    expect(find.text('LUDO'), findsOneWidget);
    expect(find.text('Continue game'), findsNothing);

    await tester.tap(find.text('Play vs Computer'));
    await tester.pumpAndSettle();
    expect(find.text('New Game'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(4));

    await tester.tap(find.text('2 Players'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));

    await tester.tap(find.text('Start Game'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('Your turn — tap the dice'), findsOneWidget);

    // Roll: a 2 with everything in the yard means no move, so the CPU plays.
    await tester.tap(find.bySemanticsLabel('Roll dice'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Rolling…'), findsOneWidget);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Your turn — tap the dice'), findsOneWidget);
    expect(s.games.load()!.turnCount, 2);

    // Pause → Save & Exit returns home with a resumable game.
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.text('Save & Exit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Continue game'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(GameScreen), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('pass & play setup lets every seat be human', (tester) async {
    await setSize(tester, const Size(390, 844));
    await tester.pumpWidget(LudoApp(services: services()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pass & Play'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.tap(find.text('3 Players'));
    await tester.pumpAndSettle();
    expect(find.text('Player 3'), findsOneWidget);
    expect(find.byIcon(Icons.smart_toy_rounded), findsWidgets); // toggle options exist
    await teardown(tester);
  });

  for (final size in const [
    Size(320, 568), // small phone
    Size(360, 640),
    Size(412, 915), // tall modern phone
    Size(600, 960), // small tablet
    Size(800, 1280), // tablet
    Size(1024, 768), // wide window / split screen
  ]) {
    testWidgets('game screen lays out without overflow at ${size.width.toInt()}×${size.height.toInt()}', (
      tester,
    ) async {
      await setSize(tester, size);
      await tester.pumpWidget(host(services(), GameScreen(initial: midGame())));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('tap the dice'), findsOneWidget);
      // Board fits on screen.
      final board = tester.getRect(find.byType(LudoBoardView));
      expect(board.right, lessThanOrEqualTo(size.width + 0.1));
      expect(board.bottom, lessThanOrEqualTo(size.height + 0.1));
      await teardown(tester);
    });
  }

  for (final size in const [Size(320, 568), Size(800, 1280)]) {
    testWidgets('menus fit at ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
      await setSize(tester, size);
      await tester.pumpWidget(LudoApp(services: services()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final label in ['Settings', 'Stats', 'How to Play']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: label);
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Play vs Computer'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await teardown(tester);
    });
  }

  testWidgets('human picks a token by tapping the board', (tester) async {
    await setSize(tester, const Size(412, 915));
    final s = services(dice: [3, 1, 1, 1]);
    final state = buildState(
      tokens: {
        PlayerColor.red: [10, 20, kYard, kYard],
        PlayerColor.yellow: [kYard, kYard, kYard, kYard],
      },
      computers: {PlayerColor.yellow},
      mode: GameMode.vsComputer,
    );
    await tester.pumpWidget(host(s, GameScreen(initial: state)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.bySemanticsLabel('Roll dice'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tap a glowing token to move 3'), findsOneWidget);

    // Red progress 20 = track index 20 = grid cell (12, 6).
    final board = tester.getRect(find.byType(LudoBoardView));
    final cell = board.width / 15;
    await tester.tapAt(board.topLeft + Offset(12.5 * cell, 6.5 * cell));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(s.games.load()!.playerOf(PlayerColor.red).tokens, [10, 23, kYard, kYard]);
    await teardown(tester);
  });

  testWidgets('result screen shows standings and play again', (tester) async {
    await setSize(tester, const Size(390, 844));
    final finished = rollAndMove(
      buildState(
        tokens: {
          PlayerColor.red: [kFinish, kFinish, kFinish, 55],
          PlayerColor.yellow: [20, kYard, kYard, kYard],
        },
        computers: {PlayerColor.yellow},
        mode: GameMode.vsComputer,
      ),
      1,
      3,
    ).state;
    await tester.pumpWidget(host(services(), ResultScreen(result: finished)));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Victory!'), findsOneWidget);
    expect(find.text('1st'), findsOneWidget);
    expect(find.text('2nd'), findsOneWidget);
    await tester.tap(find.text('Play Again'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(GameScreen), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('stats screen shows recorded games', (tester) async {
    await setSize(tester, const Size(390, 844));
    final s = services();
    final finished = rollAndMove(
      buildState(
        tokens: {
          PlayerColor.red: [kFinish, kFinish, kFinish, 55],
          PlayerColor.yellow: [20, kYard, kYard, kYard],
        },
        computers: {PlayerColor.yellow},
        mode: GameMode.vsComputer,
      ),
      1,
      3,
    ).state;
    await s.stats.recordGame(finished);
    await tester.pumpWidget(host(s, const StatsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Wins'), findsOneWidget);
    expect(find.text('Recent matches'), findsOneWidget);
    expect(find.text('Won'), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('settings changes persist', (tester) async {
    await setSize(tester, const Size(390, 844));
    final store = MemoryStore();
    final s = services(store: store);
    await tester.pumpWidget(LudoApp(services: s));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sound effects'));
    await tester.pumpAndSettle();
    expect(s.settings.settings.soundEnabled, isFalse);
    expect(s.audio.enabled, isFalse);
    expect(store.data['ludo.settings'], contains('"soundEnabled":false'));
    await teardown(tester);
  });

  testWidgets('a full computer-only game reaches the result screen', (tester) async {
    await setSize(tester, const Size(412, 915));
    final s = AppServices(
      store: MemoryStore(),
      audio: SilentAudioService(),
      haptics: HapticsService(enabled: false),
      createDice: () => RandomDice.seeded(5),
      createAi: () => LudoAi(random: Random(2)),
    );
    final state = buildState(
      tokens: {
        PlayerColor.red: [50, 52, 54, kFinish],
        PlayerColor.yellow: [48, 53, kFinish, kFinish],
      },
      computers: {PlayerColor.red, PlayerColor.yellow},
      mode: GameMode.vsComputer,
    );
    await tester.pumpWidget(host(s, GameScreen(initial: state)));
    for (var i = 0; i < 600 && find.byType(ResultScreen).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(s.stats.loadStats().gamesPlayed, 1);
    await teardown(tester);
  });
}
