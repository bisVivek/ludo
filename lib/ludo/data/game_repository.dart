import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/storage/key_value_store.dart';
import '../domain/models/game_state.dart';

/// Saves and restores the unfinished game.
class GameRepository {
  GameRepository(this._store);

  static const _key = 'ludo.savedGame';

  final KeyValueStore _store;

  Future<void> save(GameState state) async {
    if (state.isFinished) {
      await clear();
      return;
    }
    await _store.setString(_key, jsonEncode(state.toJson()));
  }

  /// Returns the saved game, or `null` if there is none. A corrupted or
  /// incompatible save is discarded rather than crashing the app.
  GameState? load() {
    final raw = _store.getString(_key);
    if (raw == null) return null;
    try {
      final state = GameState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (state.isFinished) return null;
      return state;
    } catch (e) {
      debugPrint('Discarding unreadable saved game: $e');
      _store.remove(_key);
      return null;
    }
  }

  bool get hasSave => load() != null;

  Future<void> clear() => _store.remove(_key);
}
