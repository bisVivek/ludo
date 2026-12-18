# Ludo Offline

A complete Ludo game for Android and iOS, built with Flutter. It runs entirely on the
device: there is no backend, no account and no network access. The Android release
build does not even request the `INTERNET` permission.

- **Modes:** play against 1–3 computer opponents, or pass & play with 2–4 people on one device. Any seat can be a human or a computer.
- **Rules:** classic Ludo, with house rules you can switch on or off in Settings.
- **Saving:** the game saves itself after every roll and move, and when the app goes to the background. Reopen the app and choose **Continue game**.
- **Statistics:** lifetime stats (wins, losses, streaks, fastest win, captures), per-player records and the last 50 matches.
- **Look and feel:** a bright, casual "sky" style with chunky outlined titles, glossy buttons and popups. An animated title screen leads to a hub with Stats, Play and Rules tabs, quick-start popups, game options and a profile editor (name, avatar, colour).
- **3D board:** tap **3D** during a game to tilt the board into perspective with standing pawns; tap **2D** to go back. The choice is remembered (also in Settings).
- **Your seat:** against the computer, your seat shows your profile avatar, your current profile name and a YOU tag.

## Running

```sh
flutter pub get
flutter run                 # debug on a connected device
flutter test                # all automated tests
flutter build apk --release # or: flutter build appbundle
```

## Architecture

```
lib/
  main.dart, app.dart        start-up, theme, composition root (AppScope / AppServices)
  core/
    services/                audio (pooled low-latency SFX) and haptics, both mutable from settings
    storage/                 KeyValueStore port: SharedPreferences, or in-memory for tests
    theme/                   colours, typography, formatting helpers
  ludo/
    domain/                  pure Dart, no Flutter imports, fully unit-tested
      models/                PlayerColor, LudoRules, LudoPlayer, GameState, Move
      board/                 BoardGeometry (track maths, safe squares), BoardLayout (grid coordinates)
      engine/                LudoEngine (all rules, pure state transitions), Dice
      ai/                    LudoAi (weighted move evaluation, three difficulty levels)
    data/                    versioned JSON repositories: saved game, settings, stats and history
    application/             GameController (turn flow, animation sequencing, AI scheduling,
                             autosave, pause/background), SettingsController, GameFactory
    presentation/
      screens/               splash, home hub (+ popups), setup, game, result, settings, stats, how-to-play
      widgets/               board painter, 3D-capable board view, tokens and pawns, dice, player panels,
                             shared game UI kit (common.dart), confetti, toasts
tool/
  generate_sounds.dart       synthesises every sound effect (no third-party audio)
  generate_icons.dart        renders the launcher icons
```

Each layer has one job:

- **Engine.** `LudoEngine` is deterministic. It takes a `GameState` and a dice value and
  returns a new `GameState`. Randomness comes only from an injected `Dice`, so any game can
  be replayed in a test.
- **Controller.** `GameController` decides *when* to call the engine and keeps display state
  for the UI, such as each token's position while a move animates step by step. It never
  decides *what* is legal.
- **Board layout.** All board positions come from `BoardLayout`, which describes red's
  quarter once and rotates it for the other three colours. The painter, the tokens and the
  tests all read from it.
- **3D view.** `LudoBoardView` draws the same flat board through one perspective matrix
  (`LudoBoardView.boardMatrix`); pawns are counter-rotated so they stand up. Taps are matched
  in screen space against each token's projected position, so selection works in 2D and 3D.

## Rules

| Rule | Default | Setting |
| --- | --- | --- |
| Roll needed to leave the yard | 6 | "Enter on 1 or 6" |
| Extra roll on a 6 | on | yes |
| Three 6s in a row forfeit the turn | on | yes |
| Extra roll on a capture | on | yes |
| Extra roll on reaching home | on | yes |
| Start squares and star squares are safe | on | yes (each separately) |
| Blockades (two tokens of one colour block opponents) | off | yes |
| Exact roll needed to finish | on | yes |
| Keep playing to decide every place | on | yes |
| End the game once only computers are left | on | engine option |

Every rule is a field on `LudoRules`. A new variant is just a new preset and doesn't touch
the engine. A saved game stores its own rules, so changing settings never affects a game
already in progress.

## Computer opponents

`LudoAi` scores every legal move as a weighted sum of these features:

- finishing a token
- capturing, weighted by how far the captured token had travelled
- leaving the yard
- entering the home column
- landing on a safe square
- escaping a threat
- danger, measured as the expected number of opponents that can reach the landing square next roll
- forming a blockade
- pressure on opponent tokens ahead
- raw progress

The levels differ as follows:

- **Hard** uses defensive weights and no randomness.
- **Medium** adds a little randomness.
- **Easy** plays a random move about a third of the time.

A test checks that the hard AI beats a random mover in more than 65% of 120 seeded games.

## Persistence and robustness

- Saves are versioned JSON (`schemaVersion`). Unreadable, corrupted or future-version
  saves are discarded rather than crashing the app.
- A game interrupted mid-animation resumes from the last stable state: either the pending
  roll waiting for a move, or the next roll.
- Statistics are recorded once per game id, so a crash or retry never double-counts.
- If platform storage is unavailable at start-up, the app falls back to in-memory storage
  and stays playable.

## Tests (129)

- `test/domain`: board geometry, dice, every rule including sixes, captures, safe squares,
  blockades, the home path, winning and turn rotation for every player combination, fuzzed
  full games checking invariants, AI decisions and strength, and save serialisation and
  corruption handling.
- `test/data`: game save/restore (also against real SharedPreferences), settings, stats,
  history, idempotency and corrupt data.
- `test/application`: controller turn flow, autosave and restore, pause and background,
  computer turns, three sixes, captures, 2/3/4-player computer games running to completion,
  and disposal mid-game.
- `test/widget`: the full user flow (splash → hub → quick play or setup → play → save & exit →
  continue), quick-play popups, the profile editor, the 3D toggle, token selection by tapping
  both the flat and the 3D board, your name and avatar on your seat, the result and stats
  screens, persistence of settings, and 2D and 3D layout checks at six screen sizes from
  320×568 to tablet and wide windows.

## Before releasing to a store

1. **Signing.** Create an upload keystore and configure `signingConfigs` in
   `android/app/build.gradle.kts`. The release build currently uses the debug key.
2. **Application id.** Replace `com.offline.ludo.ludo_offline` with your own id. On iOS, set the
   bundle id and team in Xcode.
3. **Size.** Ship an app bundle (`flutter build appbundle`). The universal APK is about 49 MB
   because it contains every CPU architecture.
4. **Store assets.** You still need screenshots, a feature graphic and a privacy policy. A
   policy is easy to write here, because the app collects no data.
5. **iOS.** Build and run on a Mac with Xcode, since iOS can't be built on Windows.
6. **Device testing.** Run a manual pass on a low-end Android phone and on a tablet.
