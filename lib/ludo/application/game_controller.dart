import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/services/audio_service.dart';
import '../../core/services/haptics_service.dart';
import '../data/game_repository.dart';
import '../data/settings_repository.dart';
import '../data/stats_repository.dart';
import '../domain/ai/ludo_ai.dart';
import '../domain/engine/dice.dart';
import '../domain/engine/ludo_engine.dart';
import '../domain/models/game_state.dart';
import '../domain/models/move.dart';
import '../domain/models/player.dart';
import '../domain/models/player_color.dart';

enum GameEventKind { capture, home, bonus, sixes, noMoves, finished }

/// A short-lived message shown over the board ("Red captured Blue!").
@immutable
class GameEvent {
  const GameEvent(this.id, this.kind, this.text, {this.color, this.token, this.actor});
  final int id;
  final GameEventKind kind;
  final String text;
  final PlayerColor? color;

  /// Token the event happened to (e.g. the captured token), if any.
  final TokenRef? token;

  /// Token that caused the event (e.g. the capturing token), if any.
  final TokenRef? actor;
}

/// Timing for every gameplay beat, scaled by [GameSpeed].
@immutable
class GameTimings {
  const GameTimings({
    this.roll = const Duration(milliseconds: 650),
    this.step = const Duration(milliseconds: 165),
    this.aiThink = const Duration(milliseconds: 420),
    this.turnPause = const Duration(milliseconds: 380),
    this.autoMove = const Duration(milliseconds: 260),
    this.noMoves = const Duration(milliseconds: 850),
    this.captureReturn = const Duration(milliseconds: 520),
    this.finishCelebration = const Duration(milliseconds: 1800),
  });

  factory GameTimings.forSpeed(GameSpeed speed) {
    Duration s(int ms) => Duration(milliseconds: (ms * speed.factor).round());
    return GameTimings(
      roll: s(650),
      step: s(165),
      aiThink: s(420),
      turnPause: s(380),
      autoMove: s(260),
      noMoves: s(850),
      captureReturn: s(520),
      finishCelebration: const Duration(milliseconds: 1800),
    );
  }

  /// Zero delays, for tests.
  static const instant = GameTimings(
    roll: Duration.zero,
    step: Duration.zero,
    aiThink: Duration.zero,
    turnPause: Duration.zero,
    autoMove: Duration.zero,
    noMoves: Duration.zero,
    captureReturn: Duration.zero,
    finishCelebration: Duration.zero,
  );

  final Duration roll;
  final Duration step;
  final Duration aiThink;
  final Duration turnPause;
  final Duration autoMove;
  final Duration noMoves;
  final Duration captureReturn;
  final Duration finishCelebration;
}

class _Cancelled implements Exception {}

/// Orchestrates one game: turns, dice, animation sequencing, computer
/// players, autosave and pause/background handling.
///
/// The rules live in [LudoEngine]; this class only decides *when* to call it
/// and exposes display state for the UI.
class GameController extends ChangeNotifier {
  GameController({
    required GameState initial,
    required this._dice,
    required this._ai,
    required this._games,
    required this._stats,
    required this._audio,
    required this._haptics,
    this.timings = const GameTimings(),
    this.autoMoveSingleOption = true,
    this.onGameOver,
  }) : _state = initial,
       _baseElapsedMs = initial.elapsedMs,
       _diceFace = initial.diceValue {
    _syncDisplay();
    if (initial.phase == GamePhase.awaitingMove && initial.diceValue != null) {
      _legalMoves = LudoEngine.legalMoves(initial, initial.diceValue!);
    }
  }

  final Dice _dice;
  final LudoAi _ai;
  final GameRepository _games;
  final StatsRepository _stats;
  final AudioService _audio;
  final HapticsService _haptics;
  final GameTimings timings;
  final bool autoMoveSingleOption;

  /// Called once, after the end-of-game celebration.
  final void Function(GameState finished)? onGameOver;

  GameState _state;
  List<Move> _legalMoves = const [];
  final Map<TokenRef, int> _display = {};
  final Map<TokenRef, int> _hops = {};
  final Set<TokenRef> _returning = {};
  TokenRef? _movingToken;
  int? _diceFace;
  bool _rolling = false;
  int _rollCount = 0;
  GameEvent? _event;
  int _eventId = 0;
  int _celebrationId = 0;

  bool _busy = false;
  bool _started = false;
  bool _paused = false;
  bool _backgrounded = false;
  bool _disposed = false;
  bool _gameOverHandled = false;
  bool _discarded = false;
  Completer<void>? _resume;
  final Stopwatch _clock = Stopwatch();
  final int _baseElapsedMs;
  Future<void> _pendingSave = Future.value();

  // ---------------------------------------------------------------------------
  // Read-only view for the UI
  // ---------------------------------------------------------------------------

  GameState get state => _state;
  bool get isRolling => _rolling;
  bool get isBusy => _busy;
  bool get isPaused => _paused;

  /// Value currently shown on the die (null before the first roll).
  int? get diceFace => _diceFace;

  /// Increments with every roll; lets the dice widget restart its animation.
  int get rollCount => _rollCount;
  GameEvent? get lastEvent => _event;

  /// Increments whenever confetti should play.
  int get celebrationId => _celebrationId;
  TokenRef? get movingToken => _movingToken;

  /// Progress at which to draw [token] right now (lags the engine while a
  /// move animates step by step).
  int displayProgress(TokenRef token) => _display[token] ?? kYard;

  /// Number of hops [token] has made; changes on each animated step.
  int hopCount(TokenRef token) => _hops[token] ?? 0;
  bool isReturning(TokenRef token) => _returning.contains(token);

  int get elapsedMs => _baseElapsedMs + _clock.elapsedMilliseconds;

  bool get isHumanTurn => !_state.isFinished && !_state.currentPlayer.isComputer;

  bool get canRoll => _started && !_busy && !_paused && isHumanTurn && _state.phase == GamePhase.awaitingRoll;

  bool get awaitingHumanMove =>
      _started && !_busy && !_paused && isHumanTurn && _state.phase == GamePhase.awaitingMove && _legalMoves.isNotEmpty;

  /// Tokens the human may tap right now.
  Set<TokenRef> get movableTokens => awaitingHumanMove ? {for (final m in _legalMoves) m.token} : const {};

  /// Where a movable token would land, keyed by token.
  Move? moveFor(TokenRef token) => _legalMoves.where((m) => m.token == token).firstOrNull;

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  /// Starts (or resumes, for a restored save) the game loop.
  void start() {
    if (_started || _disposed) return;
    _started = true;
    _clock.start();
    _save();
    notifyListeners();
    _drive();
  }

  /// Pauses for an in-game menu.
  void pause() {
    if (_paused) return;
    _paused = true;
    _updateClock();
    _save();
    notifyListeners();
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    _updateClock();
    _wake();
    notifyListeners();
  }

  /// Called when the app goes to / returns from the background.
  void setBackgrounded(bool value) {
    if (_backgrounded == value) return;
    _backgrounded = value;
    _updateClock();
    if (value) {
      _save();
    } else {
      _wake();
    }
  }

  /// Abandons this game: deletes its save and stops all further saving
  /// (used when restarting or quitting without keeping progress).
  Future<void> discard() async {
    _discarded = true;
    await _pendingSave;
    await _games.clear();
  }

  /// Flushes the current state to storage (e.g. before leaving the screen).
  Future<void> saveNow() {
    _save();
    return _pendingSave;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _save();
    _disposed = true;
    _clock.stop();
    _wake();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Human actions
  // ---------------------------------------------------------------------------

  Future<void> rollDice() async {
    if (!canRoll) return;
    await _exclusive(_doRoll);
  }

  /// Moves [token] if it is a legal choice. Returns whether a move was made.
  Future<bool> selectToken(TokenRef token) async {
    if (!awaitingHumanMove) return false;
    final move = moveFor(token);
    if (move == null) {
      _haptics.trigger(HapticKind.light);
      return false;
    }
    await _exclusive(() => _doMove(move));
    return true;
  }

  // ---------------------------------------------------------------------------
  // Game loop
  // ---------------------------------------------------------------------------

  Future<void> _exclusive(Future<void> Function() action) async {
    _busy = true;
    _notify();
    try {
      await action();
    } on _Cancelled {
      return;
    } finally {
      _busy = false;
    }
    _notify();
    await _drive();
  }

  /// Advances the game until a human needs to act (or the game ends).
  Future<void> _drive() async {
    if (_busy || _disposed || !_started) return;
    _busy = true;
    try {
      while (!_disposed) {
        if (_paused || _backgrounded) await _waitUntilActive();
        final s = _state;
        if (s.isFinished) {
          await _handleGameOver();
          break;
        }
        final player = s.currentPlayer;
        if (s.phase == GamePhase.awaitingRoll) {
          if (!player.isComputer) break;
          await _delay(timings.turnPause);
          await _doRoll();
          continue;
        }
        // Awaiting a move.
        _legalMoves = LudoEngine.legalMoves(s, s.diceValue!);
        final distinct = LudoEngine.distinctMoves(_legalMoves);
        Move move;
        if (player.isComputer) {
          await _delay(timings.aiThink);
          move = _ai.chooseMove(s, _legalMoves);
        } else if (autoMoveSingleOption && distinct.length == 1) {
          _notify();
          await _delay(timings.autoMove);
          move = distinct.single;
        } else {
          break; // Wait for the human to pick a token.
        }
        await _doMove(move);
      }
    } on _Cancelled {
      return;
    } finally {
      _busy = false;
    }
    _notify();
  }

  Future<void> _doRoll() async {
    _legalMoves = const [];
    _rolling = true;
    _rollCount++;
    _audio.play(Sfx.dice);
    _haptics.trigger(HapticKind.light);
    _notify();

    await _delay(timings.roll);
    final value = _dice.roll();
    final roller = _state.currentPlayer;
    final result = LudoEngine.roll(_state, value);
    _rolling = false;
    _diceFace = value;
    _notify();

    switch (result.outcome) {
      case RollOutcome.awaitingMove:
        _legalMoves = result.moves;
        _commit(result.state);
      case RollOutcome.forfeitedSixes:
        _emit(GameEventKind.sixes, 'Three sixes in a row — turn over', roller.color);
        _audio.play(Sfx.noMove);
        _haptics.trigger(HapticKind.medium);
        await _delay(timings.noMoves);
        _commit(result.state);
      case RollOutcome.noMoves:
        final again = result.state.currentPlayer.color == roller.color;
        _emit(GameEventKind.noMoves, again ? 'No moves — roll again' : 'No moves', roller.color);
        if (!again) _audio.play(Sfx.noMove);
        await _delay(timings.noMoves);
        _commit(result.state);
    }
  }

  Future<void> _doMove(Move move) async {
    _legalMoves = const [];
    _movingToken = move.token;
    _haptics.trigger(HapticKind.selection);

    for (final p in move.path) {
      _display[move.token] = p;
      _hops[move.token] = hopCount(move.token) + 1;
      _audio.play(move.isEntry ? Sfx.enter : Sfx.step);
      _notify();
      await _delay(timings.step);
    }

    final mover = _state.currentPlayer;
    final result = LudoEngine.applyMove(_state, move);

    if (move.isCapture) {
      _audio.play(Sfx.capture);
      _haptics.trigger(HapticKind.heavy);
      for (final c in move.captures) {
        _returning.add(c.token);
        _display[c.token] = kYard;
      }
      final victim = _state.playerOf(move.captures.first.token.color);
      _emit(
        GameEventKind.capture,
        '${mover.name} captured ${victim.name}!',
        mover.color,
        token: move.captures.first.token,
        actor: move.token,
      );
      await _delay(timings.captureReturn);
      _returning.clear();
    }

    if (move.reachesFinish) {
      _audio.play(Sfx.home);
      _haptics.trigger(HapticKind.medium);
      if (result.playerFinished == null) {
        _emit(GameEventKind.home, 'Token home!', mover.color, token: move.token);
      }
    }

    _movingToken = null;
    if (result.playerFinished != null && !result.gameOver) {
      final rank = result.state.playerOf(mover.color).finishRank!;
      _celebrationId++;
      _audio.play(Sfx.win);
      _emit(GameEventKind.finished, '${mover.name} finished ${_ordinal(rank)}!', mover.color);
    } else if (result.extraTurn && !move.isCapture && !move.reachesFinish) {
      _emit(GameEventKind.bonus, 'Six! Roll again', mover.color);
    }
    _commit(result.state);
  }

  Future<void> _handleGameOver() async {
    if (_gameOverHandled) return;
    _gameOverHandled = true;
    _clock.stop();
    _state = _state.copyWith(elapsedMs: elapsedMs);
    _celebrationId++;
    _audio.play(Sfx.win);
    _haptics.trigger(HapticKind.heavy);
    final winner = _state.playerOf(_state.rankings.first);
    _emit(GameEventKind.finished, '${winner.name} wins!', winner.color);
    try {
      await _stats.recordGame(_state);
      // Let any autosave from an earlier move land first, or it could
      // re-create a "continue" save of a game that has already ended.
      await _pendingSave;
      await _games.clear();
    } catch (e) {
      debugPrint('Could not record finished game: $e');
    }
    await _delay(timings.finishCelebration, honourPause: false);
    onGameOver?.call(_state);
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  void _commit(GameState next) {
    final previous = _state.currentPlayer.color;
    _state = next.copyWith(elapsedMs: elapsedMs);
    _syncDisplay();
    if (!next.isFinished && next.currentPlayer.color != previous) {
      _audio.play(Sfx.turn);
    }
    _save();
    _notify();
  }

  void _syncDisplay() {
    for (final p in _state.players) {
      for (var i = 0; i < kTokensPerPlayer; i++) {
        final ref = TokenRef(p.color, i);
        if (ref == _movingToken) continue;
        _display[ref] = p.tokens[i];
      }
    }
  }

  void _emit(GameEventKind kind, String text, PlayerColor color, {TokenRef? token, TokenRef? actor}) {
    _event = GameEvent(++_eventId, kind, text, color: color, token: token, actor: actor);
    _notify();
  }

  void _save() {
    if (_disposed || _discarded || _state.isFinished) return;
    final snapshot = _state.copyWith(elapsedMs: elapsedMs);
    _pendingSave = _pendingSave.then((_) => _games.save(snapshot)).catchError((Object e) {
      debugPrint('Autosave failed: $e');
    });
  }

  void _updateClock() {
    final running = _started && !_paused && !_backgrounded && !_disposed && !_state.isFinished;
    if (running) {
      _clock.start();
    } else {
      _clock.stop();
    }
  }

  Future<void> _delay(Duration d, {bool honourPause = true}) async {
    if (d > Duration.zero) await Future<void>.delayed(d);
    if (_disposed) throw _Cancelled();
    if (honourPause && (_paused || _backgrounded)) await _waitUntilActive();
  }

  Future<void> _waitUntilActive() async {
    while ((_paused || _backgrounded) && !_disposed) {
      _resume ??= Completer<void>();
      await _resume!.future;
    }
    if (_disposed) throw _Cancelled();
  }

  void _wake() {
    final c = _resume;
    _resume = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static String _ordinal(int n) => switch (n) {
    1 => '1st',
    2 => '2nd',
    3 => '3rd',
    _ => '${n}th',
  };
}
