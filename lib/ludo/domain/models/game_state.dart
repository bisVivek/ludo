import 'ludo_rules.dart';
import 'player.dart';
import 'player_color.dart';

enum GameMode {
  vsComputer,
  localMultiplayer;

  String get label => switch (this) {
    GameMode.vsComputer => 'vs Computer',
    GameMode.localMultiplayer => 'Pass & Play',
  };
}

enum GamePhase { awaitingRoll, awaitingMove, finished }

/// Immutable, serialisable snapshot of a whole game. The engine produces new
/// snapshots; nothing mutates one in place.
class GameState {
  const GameState({
    required this.id,
    required this.mode,
    required this.rules,
    required this.players,
    required this.currentIndex,
    required this.phase,
    required this.startedAt,
    this.diceValue,
    this.consecutiveSixes = 0,
    this.rankings = const [],
    this.turnCount = 0,
    this.elapsedMs = 0,
  });

  static const int schemaVersion = 1;

  final String id;
  final GameMode mode;
  final LudoRules rules;

  /// Players in turn order.
  final List<LudoPlayer> players;
  final int currentIndex;
  final GamePhase phase;

  /// The last value rolled. Set while [phase] is [GamePhase.awaitingMove].
  final int? diceValue;
  final int consecutiveSixes;

  /// Colours in the order they finished (1st place first).
  final List<PlayerColor> rankings;

  /// Number of dice rolls taken so far.
  final int turnCount;
  final DateTime startedAt;

  /// Active play time, excluding time spent paused or in the background.
  final int elapsedMs;

  LudoPlayer get currentPlayer => players[currentIndex];
  bool get isFinished => phase == GamePhase.finished;

  LudoPlayer playerOf(PlayerColor color) => players.firstWhere((p) => p.color == color);

  int indexOf(PlayerColor color) => players.indexWhere((p) => p.color == color);

  bool get hasHumans => players.any((p) => !p.isComputer);

  /// Players ordered by final placement (only meaningful once finished).
  List<LudoPlayer> get standings {
    final ranked = [...players]..sort((a, b) => (a.finishRank ?? 99).compareTo(b.finishRank ?? 99));
    return ranked;
  }

  GameState copyWith({
    List<LudoPlayer>? players,
    int? currentIndex,
    GamePhase? phase,
    int? Function()? diceValue,
    int? consecutiveSixes,
    List<PlayerColor>? rankings,
    int? turnCount,
    int? elapsedMs,
  }) => GameState(
    id: id,
    mode: mode,
    rules: rules,
    players: players ?? this.players,
    currentIndex: currentIndex ?? this.currentIndex,
    phase: phase ?? this.phase,
    startedAt: startedAt,
    diceValue: diceValue != null ? diceValue() : this.diceValue,
    consecutiveSixes: consecutiveSixes ?? this.consecutiveSixes,
    rankings: rankings ?? this.rankings,
    turnCount: turnCount ?? this.turnCount,
    elapsedMs: elapsedMs ?? this.elapsedMs,
  );

  GameState replacePlayer(LudoPlayer player) {
    final idx = indexOf(player.color);
    final next = List<LudoPlayer>.of(players);
    next[idx] = player;
    return copyWith(players: List.unmodifiable(next));
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'id': id,
    'mode': mode.name,
    'rules': rules.toJson(),
    'players': players.map((p) => p.toJson()).toList(),
    'currentIndex': currentIndex,
    'phase': phase.name,
    'diceValue': diceValue,
    'consecutiveSixes': consecutiveSixes,
    'rankings': rankings.map((c) => c.name).toList(),
    'turnCount': turnCount,
    'startedAt': startedAt.toIso8601String(),
    'elapsedMs': elapsedMs,
  };

  /// Parses and validates a saved game. Throws [FormatException] for anything
  /// that would leave the engine in an inconsistent state.
  factory GameState.fromJson(Map<String, dynamic> json) {
    final version = json['schemaVersion'];
    if (version is! int || version > schemaVersion) {
      throw const FormatException('Unsupported save version');
    }
    final players = (json['players'] as List)
        .map((p) => LudoPlayer.fromJson(Map<String, dynamic>.from(p as Map)))
        .toList();
    if (players.length < 2 || players.length > 4) {
      throw const FormatException('Invalid player count');
    }
    if (players.map((p) => p.color).toSet().length != players.length) {
      throw const FormatException('Duplicate player colours');
    }
    final currentIndex = json['currentIndex'] as int;
    if (currentIndex < 0 || currentIndex >= players.length) {
      throw const FormatException('Invalid current player');
    }
    final phaseName = json['phase'] as String;
    final phase = GamePhase.values.firstWhere(
      (p) => p.name == phaseName,
      orElse: () => throw FormatException('Unknown phase $phaseName'),
    );
    final dice = json['diceValue'] as int?;
    if (dice != null && (dice < 1 || dice > 6)) {
      throw const FormatException('Invalid dice value');
    }
    if (phase == GamePhase.awaitingMove && dice == null) {
      throw const FormatException('Missing dice value for pending move');
    }
    final modeName = json['mode'] as String;
    return GameState(
      id: json['id'] as String,
      mode: GameMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => throw FormatException('Unknown mode $modeName'),
      ),
      rules: LudoRules.fromJson(Map<String, dynamic>.from(json['rules'] as Map)),
      players: List.unmodifiable(players),
      currentIndex: currentIndex,
      phase: phase,
      diceValue: dice,
      consecutiveSixes: json['consecutiveSixes'] as int? ?? 0,
      rankings: List.unmodifiable(
        (json['rankings'] as List? ?? const []).map((c) => PlayerColor.fromName(c as String)),
      ),
      turnCount: json['turnCount'] as int? ?? 0,
      startedAt: DateTime.parse(json['startedAt'] as String),
      elapsedMs: json['elapsedMs'] as int? ?? 0,
    );
  }
}
