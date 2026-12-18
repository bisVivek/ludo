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
import 'package:ludo_offline/ludo/presentation/screens/home_screen.dart';
import 'package:ludo_offline/ludo/presentation/screens/result_screen.dart';
import 'package:ludo_offline/ludo/presentation/screens/setup_screen.dart';
import 'package:ludo_offline/ludo/presentation/screens/splash_screen.dart';
import 'package:ludo_offline/ludo/presentation/screens/stats_screen.dart';
import 'package:ludo_offline/ludo/presentation/widgets/common.dart';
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
  child: MaterialApp(theme: buildAppTheme(), navigatorObservers: [homeRouteObserver], home: child),
);

Future<void> setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Pumps frames for [ms]. The splash and hub animate forever, so
/// `pumpAndSettle` would never return on them.
Future<void> frames(WidgetTester tester, [int ms = 1200]) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Outlined game text paints its label in layers; the fill (last) is on top.
Finder label(String text) => find.text(text).last;

/// Unmounts everything and lets pending game timers drain.
Future<void> teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

/// Launches the app and taps through the splash screen to the hub.
Future<void> openHub(WidgetTester tester, AppServices s) async {
  await tester.pumpWidget(LudoApp(services: s));
  await frames(tester, 2000);
  expect(find.byType(SplashScreen), findsOneWidget);
  await tester.tap(label('Play'));
  await frames(tester);
  expect(find.byType(HomeScreen), findsOneWidget);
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

GameState humanWin() => rollAndMove(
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

void main() {
  // A tap that lands on some other widget means a button can't be pressed
  // there on a real phone, so treat it as a failure, not a warning.
  WidgetController.hitTestWarningShouldBeFatal = true;
  nameTests();
  testWidgets('splash → hub → customize → game → save & exit → continue', (tester) async {
    await setSize(tester, const Size(412, 915));
    final s = services(dice: [2]);
    await openHub(tester, s);
    expect(find.text('Continue game'), findsNothing);

    await tester.tap(label('vs Computer'));
    await frames(tester, 600);
    expect(find.text('Customize'), findsWidgets);
    await tester.tap(label('Customize'));
    await frames(tester, 800);
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(4));

    await tester.tap(label('2 Players'));
    await frames(tester, 400);
    expect(find.byType(TextField), findsNWidgets(2));

    await tester.tap(label('Start Game'));
    await frames(tester, 800);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('Your turn — tap the dice'), findsOneWidget);

    // Roll: a 2 with everything in the yard means no move, so the CPU plays.
    await tester.tap(find.bySemanticsLabel('Roll dice'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Rolling…'), findsOneWidget);
    await frames(tester, 4000);
    expect(find.text('Your turn — tap the dice'), findsOneWidget);
    expect(s.games.load()!.turnCount, 2);

    // Pause → Save & Exit returns to the hub with a resumable game.
    await tester.tap(find.byTooltip('Pause'));
    await frames(tester, 500);
    expect(find.text('Game Paused'), findsWidgets);
    await tester.tap(label('Save & Exit'));
    await frames(tester, 800);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Continue game'), findsOneWidget);

    await tester.tap(label('Resume'));
    await frames(tester, 600);
    expect(find.byType(GameScreen), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('quick-play popup starts a game with the chosen bots', (tester) async {
    await setSize(tester, const Size(390, 844));
    final s = services();
    await openHub(tester, s);
    await tester.tap(label('vs Computer'));
    await frames(tester, 600);
    await tester.tap(label('1 bot'));
    await tester.tap(label('Hard'));
    await tester.pump();
    await tester.tap(find.text('Play').last);
    await frames(tester, 800);
    expect(find.byType(GameScreen), findsOneWidget);
    final saved = s.games.load()!;
    expect(saved.players.length, 2);
    expect(saved.players.where((p) => p.isComputer).single.difficulty, AiDifficulty.hard);
    await teardown(tester);
  });

  testWidgets('pass & play setup lets every seat be human', (tester) async {
    await setSize(tester, const Size(390, 844));
    await openHub(tester, services());
    await tester.tap(label('Pass & Play'));
    await frames(tester, 600);
    await tester.tap(label('Customize'));
    await frames(tester, 800);
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.tap(label('3 Players'));
    await frames(tester, 400);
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
    for (final is3d in [false, true]) {
      testWidgets(
        'game screen (${is3d ? '3D' : '2D'}) lays out without overflow at ${size.width.toInt()}×${size.height.toInt()}',
        (tester) async {
          await setSize(tester, size);
          final s = services();
          await s.settings.update(s.settings.settings.copyWith(board3d: is3d));
          await tester.pumpWidget(host(s, GameScreen(initial: midGame())));
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
          expect(find.textContaining('tap the dice'), findsOneWidget);
          // Board fits on screen.
          final board = tester.getRect(find.byType(LudoBoardView));
          expect(board.right, lessThanOrEqualTo(size.width + 0.1));
          expect(board.bottom, lessThanOrEqualTo(size.height + 0.1));
          await teardown(tester);
        },
      );
    }
  }

  for (final size in const [Size(320, 568), Size(800, 1280)]) {
    testWidgets('hub, popups and menus fit at ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
      await setSize(tester, size);
      await openHub(tester, services());
      expect(tester.takeException(), isNull);

      for (final tab in ['Stats', 'Rules']) {
        await tester.tap(label(tab));
        await frames(tester, 400);
        expect(tester.takeException(), isNull, reason: tab);
      }
      await tester.tap(label('Play'));
      await frames(tester, 400);

      await tester.tap(find.byTooltip('Options'));
      await frames(tester, 600);
      expect(find.text('Game Option'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.tap(label('Settings'));
      await frames(tester, 800);
      expect(tester.takeException(), isNull, reason: 'Settings');
      await tester.tap(find.byTooltip('Back'));
      await frames(tester, 800);

      await tester.tap(find.byTooltip('Options'));
      await frames(tester, 600);
      await tester.tap(label('Help'));
      await frames(tester, 800);
      expect(tester.takeException(), isNull, reason: 'Help');
      await tester.tap(find.byTooltip('Back'));
      await frames(tester, 800);

      await tester.tap(find.byTooltip('Profile'));
      await frames(tester, 600);
      expect(tester.takeException(), isNull, reason: 'Profile');
      await tester.tap(find.byTooltip('Close'));
      await frames(tester, 600);

      await tester.tap(label('vs Computer'));
      await frames(tester, 600);
      expect(tester.takeException(), isNull, reason: 'Quick play');
      await teardown(tester);
    });
  }

  testWidgets('profile popup saves name and avatar', (tester) async {
    await setSize(tester, const Size(390, 844));
    final s = services();
    await openHub(tester, s);
    await tester.tap(find.byTooltip('Profile'));
    await frames(tester, 600);
    await tester.enterText(find.byType(TextField), 'Mira');
    await tester.tap(find.bySemanticsLabel('Avatar 3'));
    await tester.tap(find.bySemanticsLabel('Avatar colour 5'));
    await tester.pump();
    await tester.tap(label('Save'));
    await frames(tester, 600);
    final settings = s.settings.settings;
    expect(settings.playerName, 'Mira');
    expect(settings.avatarIcon, 2);
    expect(settings.avatarColor, 4);
    expect(find.text('Mira'), findsWidgets); // shown in the hub's top bar
    await teardown(tester);
  });

  testWidgets('3D toggle tilts the board and is remembered', (tester) async {
    await setSize(tester, const Size(412, 915));
    final s = services();
    await tester.pumpWidget(host(s, GameScreen(initial: midGame())));
    await tester.pump(const Duration(milliseconds: 300));
    LudoBoardView board() => tester.widget<LudoBoardView>(find.byType(LudoBoardView));
    expect(board().tilt, 0);

    await tester.tap(find.byTooltip('Switch to 3D view'));
    await frames(tester, 900);
    expect(board().tilt, closeTo(1, 1e-6));
    expect(s.settings.settings.board3d, isTrue);
    expect(find.byTooltip('Switch to 2D view'), findsOneWidget);

    await tester.tap(find.byTooltip('Switch to 2D view'));
    await frames(tester, 900);
    expect(board().tilt, 0);
    expect(s.settings.settings.board3d, isFalse);
    await teardown(tester);
  });

  for (final is3d in [false, true]) {
    testWidgets('human picks a token by tapping the ${is3d ? '3D' : 'flat'} board', (tester) async {
      await setSize(tester, const Size(412, 915));
      final s = services(dice: [3, 1, 1, 1]);
      await s.settings.update(s.settings.settings.copyWith(board3d: is3d));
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
      LudoBoardView board() => tester.widget<LudoBoardView>(find.byType(LudoBoardView));

      // Red progress 20 = track index 20 = grid cell (12, 6). The human is
      // red, so the board is turned half way round to put red bottom-right,
      // which moves that square to (2, 8). In 3D the square is projected
      // through the same matrix the board paints with.
      final rect = tester.getRect(find.byType(LudoBoardView));
      final cell = rect.width / 15;
      expect(board().quarterTurns, 2);
      final square = Offset(2.5 * cell, 8.5 * cell);
      final target = is3d ? MatrixUtils.transformPoint(LudoBoardView.boardMatrix(rect.width, 1), square) : square;
      await tester.tapAt(rect.topLeft + target);
      await frames(tester, 3000);
      expect(s.games.load()!.playerOf(PlayerColor.red).tokens, [10, 23, kYard, kYard]);
      await teardown(tester);
    });
  }

  testWidgets('result screen shows standings, stars and play again', (tester) async {
    await setSize(tester, const Size(390, 844));
    await tester.pumpWidget(host(services(), ResultScreen(result: humanWin())));
    await frames(tester, 2000);
    expect(tester.takeException(), isNull);
    expect(find.text('Victory!'), findsWidgets);
    expect(find.text('1st'), findsOneWidget);
    expect(find.text('2nd'), findsOneWidget);
    expect(ResultScreen.starsForRank(1), 3);
    expect(ResultScreen.starsForRank(4), 0);
    await tester.tap(label('Play Again'));
    await frames(tester, 1000);
    expect(find.byType(GameScreen), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('stats screen shows recorded games', (tester) async {
    await setSize(tester, const Size(390, 844));
    final s = services();
    await s.stats.recordGame(humanWin());
    await tester.pumpWidget(host(s, const StatsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Wins'), findsOneWidget);
    expect(find.text('Recent matches'), findsWidgets);
    expect(find.text('Won'), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('settings changes persist', (tester) async {
    await setSize(tester, const Size(390, 844));
    final store = MemoryStore();
    final s = services(store: store);
    await openHub(tester, s);
    await tester.tap(find.byTooltip('Options'));
    await frames(tester, 600);
    await tester.tap(label('Settings'));
    await frames(tester, 800);
    await tester.tap(find.text('Sound effects'));
    await tester.pump();
    expect(s.settings.settings.soundEnabled, isFalse);
    expect(s.audio.enabled, isFalse);
    expect(store.data['ludo.settings'], contains('"soundEnabled":false'));

    await tester.tap(find.text('3D board'));
    await tester.pump();
    expect(s.settings.settings.board3d, isTrue);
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

void nameTests() {
  testWidgets('your seat shows your profile name, avatar and YOU tag on a small phone', (tester) async {
    await setSize(tester, const Size(320, 568));
    final s = services();
    await s.settings.update(s.settings.settings.copyWith(playerName: 'Alexandria', avatarIcon: 5, avatarColor: 3));
    // The saved game still carries the old name; the seat must show the new one.
    await tester.pumpWidget(host(s, GameScreen(initial: midGame())));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Alexandria'), findsOneWidget);
    expect(find.text('YOU'), findsOneWidget);
    // Avatar 5 is the pirate; the other seats are computers (robots).
    final faces = tester.widgetList<PlayerAvatar>(find.byType(PlayerAvatar)).map((a) => a.face).toList();
    expect(faces.where((f) => f == AvatarFace.pirate), hasLength(1));
    expect(faces.where((f) => f != AvatarFace.pirate), everyElement(AvatarFace.robot));
    expect(find.text('Your turn — tap the dice'), findsOneWidget);
    // The full name is laid out (scaled to fit), never cut to an ellipsis.
    final name = tester.widget<Text>(find.text('Alexandria'));
    expect(name.overflow, isNot(TextOverflow.ellipsis));
    final box = tester.getRect(find.text('Alexandria'));
    expect(box.width, greaterThan(20));
    await teardown(tester);
  });

  test('profile name applies only to the single human seat vs computer', () {
    final vsCpu = GameScreen.withProfileName(midGame(), 'Mira');
    expect(vsCpu.playerOf(PlayerColor.red).name, 'Mira');
    expect(vsCpu.playerOf(PlayerColor.green).name, midGame().playerOf(PlayerColor.green).name);

    final local = buildState(
      tokens: {
        PlayerColor.red: [kYard, kYard, kYard, kYard],
        PlayerColor.yellow: [kYard, kYard, kYard, kYard],
      },
      mode: GameMode.localMultiplayer,
    );
    expect(GameScreen.ownerIndex(local), isNull);
    expect(identical(GameScreen.withProfileName(local, 'Mira'), local), isTrue);
    expect(
      GameScreen.withProfileName(midGame(), '  ').playerOf(PlayerColor.red).name,
      midGame().playerOf(PlayerColor.red).name,
    );
  });
}
