import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/storage/key_value_store.dart';
import '../domain/models/game_state.dart';
import '../domain/models/player_color.dart';

@immutable
class MatchParticipant {
  const MatchParticipant({
    required this.name,
    required this.color,
    required this.isComputer,
    required this.rank,
    required this.captures,
    required this.tokensHome,
  });

  final String name;
  final PlayerColor color;
  final bool isComputer;
  final int rank;
  final int captures;
  final int tokensHome;

  Map<String, dynamic> toJson() => {
    'name': name,
    'color': color.name,
    'isComputer': isComputer,
    'rank': rank,
    'captures': captures,
    'tokensHome': tokensHome,
  };

  factory MatchParticipant.fromJson(Map<String, dynamic> j) => MatchParticipant(
    name: j['name'] as String,
    color: PlayerColor.fromName(j['color'] as String),
    isComputer: j['isComputer'] as bool,
    rank: j['rank'] as int,
    captures: j['captures'] as int? ?? 0,
    tokensHome: j['tokensHome'] as int? ?? 0,
  );
}

@immutable
class MatchRecord {
  const MatchRecord({
    required this.gameId,
    required this.endedAt,
    required this.mode,
    required this.durationMs,
    required this.turnCount,
    required this.participants,
  });

  factory MatchRecord.fromGame(GameState s, {DateTime? endedAt}) => MatchRecord(
    gameId: s.id,
    endedAt: endedAt ?? DateTime.now(),
    mode: s.mode,
    durationMs: s.elapsedMs,
    turnCount: s.turnCount,
    participants: [
      for (final p in s.standings)
        MatchParticipant(
          name: p.name,
          color: p.color,
          isComputer: p.isComputer,
          rank: p.finishRank ?? s.players.length,
          captures: p.captures,
          tokensHome: p.tokensHome,
        ),
    ],
  );

  final String gameId;
  final DateTime endedAt;
  final GameMode mode;
  final int durationMs;
  final int turnCount;

  /// Sorted by rank.
  final List<MatchParticipant> participants;

  MatchParticipant get winner => participants.first;

  /// A human won a game against the computer.
  bool get humanWonVsComputer => mode == GameMode.vsComputer && !winner.isComputer;

  Map<String, dynamic> toJson() => {
    'gameId': gameId,
    'endedAt': endedAt.toIso8601String(),
    'mode': mode.name,
    'durationMs': durationMs,
    'turnCount': turnCount,
    'participants': participants.map((p) => p.toJson()).toList(),
  };

  factory MatchRecord.fromJson(Map<String, dynamic> j) => MatchRecord(
    gameId: j['gameId'] as String,
    endedAt: DateTime.parse(j['endedAt'] as String),
    mode: GameMode.values.byName(j['mode'] as String),
    durationMs: j['durationMs'] as int,
    turnCount: j['turnCount'] as int? ?? 0,
    participants: [
      for (final p in j['participants'] as List) MatchParticipant.fromJson(Map<String, dynamic>.from(p as Map)),
    ],
  );
}

@immutable
class NamedPlayerStats {
  const NamedPlayerStats({required this.name, this.played = 0, this.wins = 0, this.captures = 0});

  final String name;
  final int played;
  final int wins;
  final int captures;

  int get losses => played - wins;

  Map<String, dynamic> toJson() => {'name': name, 'played': played, 'wins': wins, 'captures': captures};

  factory NamedPlayerStats.fromJson(Map<String, dynamic> j) => NamedPlayerStats(
    name: j['name'] as String,
    played: j['played'] as int? ?? 0,
    wins: j['wins'] as int? ?? 0,
    captures: j['captures'] as int? ?? 0,
  );
}

/// Lifetime totals. Kept separately from the (capped) match history so totals
/// are never lost when old matches roll off.
@immutable
class GameStats {
  const GameStats({
    this.gamesPlayed = 0,
    this.vsComputerGames = 0,
    this.vsComputerWins = 0,
    this.localGames = 0,
    this.humanCaptures = 0,
    this.humanTokensHome = 0,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.fastestWinMs,
    this.totalPlayMs = 0,
    this.players = const {},
    this.recordedGameIds = const [],
  });

  final int gamesPlayed;
  final int vsComputerGames;
  final int vsComputerWins;
  final int localGames;
  final int humanCaptures;
  final int humanTokensHome;
  final int currentStreak;
  final int bestStreak;
  final int? fastestWinMs;
  final int totalPlayMs;

  /// Human players keyed by lower-cased name.
  final Map<String, NamedPlayerStats> players;

  /// Recent game ids, so a game is never counted twice.
  final List<String> recordedGameIds;

  int get vsComputerLosses => vsComputerGames - vsComputerWins;
  double get winRate => vsComputerGames == 0 ? 0 : vsComputerWins / vsComputerGames;

  GameStats record(MatchRecord m) {
    if (recordedGameIds.contains(m.gameId)) return this;
    final vsCpu = m.mode == GameMode.vsComputer;
    final won = m.humanWonVsComputer;
    final streak = vsCpu ? (won ? currentStreak + 1 : 0) : currentStreak;
    final humans = m.participants.where((p) => !p.isComputer);

    final nextPlayers = Map<String, NamedPlayerStats>.of(players);
    for (final h in humans) {
      final key = h.name.trim().toLowerCase();
      final prev = nextPlayers[key] ?? NamedPlayerStats(name: h.name.trim());
      nextPlayers[key] = NamedPlayerStats(
        name: h.name.trim(),
        played: prev.played + 1,
        wins: prev.wins + (h.rank == 1 ? 1 : 0),
        captures: prev.captures + h.captures,
      );
    }

    final ids = [...recordedGameIds, m.gameId];
    return GameStats(
      gamesPlayed: gamesPlayed + 1,
      vsComputerGames: vsComputerGames + (vsCpu ? 1 : 0),
      vsComputerWins: vsComputerWins + (won ? 1 : 0),
      localGames: localGames + (vsCpu ? 0 : 1),
      humanCaptures: humanCaptures + humans.fold(0, (s, h) => s + h.captures),
      humanTokensHome: humanTokensHome + humans.fold(0, (s, h) => s + h.tokensHome),
      currentStreak: streak,
      bestStreak: streak > bestStreak ? streak : bestStreak,
      fastestWinMs: won && (fastestWinMs == null || m.durationMs < fastestWinMs!) ? m.durationMs : fastestWinMs,
      totalPlayMs: totalPlayMs + m.durationMs,
      players: Map.unmodifiable(nextPlayers),
      recordedGameIds: List.unmodifiable(ids.length > 100 ? ids.sublist(ids.length - 100) : ids),
    );
  }

  Map<String, dynamic> toJson() => {
    'gamesPlayed': gamesPlayed,
    'vsComputerGames': vsComputerGames,
    'vsComputerWins': vsComputerWins,
    'localGames': localGames,
    'humanCaptures': humanCaptures,
    'humanTokensHome': humanTokensHome,
    'currentStreak': currentStreak,
    'bestStreak': bestStreak,
    'fastestWinMs': fastestWinMs,
    'totalPlayMs': totalPlayMs,
    'players': players.map((k, v) => MapEntry(k, v.toJson())),
    'recordedGameIds': recordedGameIds,
  };

  factory GameStats.fromJson(Map<String, dynamic> j) => GameStats(
    gamesPlayed: j['gamesPlayed'] as int? ?? 0,
    vsComputerGames: j['vsComputerGames'] as int? ?? 0,
    vsComputerWins: j['vsComputerWins'] as int? ?? 0,
    localGames: j['localGames'] as int? ?? 0,
    humanCaptures: j['humanCaptures'] as int? ?? 0,
    humanTokensHome: j['humanTokensHome'] as int? ?? 0,
    currentStreak: j['currentStreak'] as int? ?? 0,
    bestStreak: j['bestStreak'] as int? ?? 0,
    fastestWinMs: j['fastestWinMs'] as int?,
    totalPlayMs: j['totalPlayMs'] as int? ?? 0,
    players: {
      for (final e in (j['players'] as Map? ?? const {}).entries)
        e.key as String: NamedPlayerStats.fromJson(Map<String, dynamic>.from(e.value as Map)),
    },
    recordedGameIds: [for (final id in j['recordedGameIds'] as List? ?? const []) id as String],
  );
}

class StatsRepository {
  StatsRepository(this._store);

  static const _statsKey = 'ludo.stats';
  static const _historyKey = 'ludo.history';
  static const maxHistory = 50;

  final KeyValueStore _store;

  GameStats loadStats() {
    final raw = _store.getString(_statsKey);
    if (raw == null) return const GameStats();
    try {
      return GameStats.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Resetting unreadable stats: $e');
      return const GameStats();
    }
  }

  /// Most recent match first.
  List<MatchRecord> loadHistory() {
    final raw = _store.getString(_historyKey);
    if (raw == null) return const [];
    try {
      return [for (final m in jsonDecode(raw) as List) MatchRecord.fromJson(Map<String, dynamic>.from(m as Map))];
    } catch (e) {
      debugPrint('Resetting unreadable history: $e');
      return const [];
    }
  }

  /// Records a finished game exactly once. Returns the updated stats.
  Future<GameStats> recordGame(GameState finished, {DateTime? endedAt}) async {
    if (!finished.isFinished) {
      throw ArgumentError('Only finished games can be recorded');
    }
    final stats = loadStats();
    if (stats.recordedGameIds.contains(finished.id)) return stats;
    final match = MatchRecord.fromGame(finished, endedAt: endedAt);
    final next = stats.record(match);
    final history = [match, ...loadHistory()].take(maxHistory).toList();
    await _store.setString(_statsKey, jsonEncode(next.toJson()));
    await _store.setString(_historyKey, jsonEncode([for (final m in history) m.toJson()]));
    return next;
  }

  Future<void> clear() async {
    await _store.remove(_statsKey);
    await _store.remove(_historyKey);
  }
}
