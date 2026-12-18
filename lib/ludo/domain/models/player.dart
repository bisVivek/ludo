import 'player_color.dart';

enum PlayerKind { human, computer }

enum AiDifficulty {
  easy,
  medium,
  hard;

  String get label => switch (this) {
    AiDifficulty.easy => 'Easy',
    AiDifficulty.medium => 'Medium',
    AiDifficulty.hard => 'Hard',
  };

  static AiDifficulty fromName(String name) => AiDifficulty.values.firstWhere(
    (d) => d.name == name,
    orElse: () => throw FormatException('Unknown difficulty: $name'),
  );
}

/// Who sits in a seat. Used to set up a new game.
class PlayerSetup {
  const PlayerSetup({
    required this.color,
    required this.name,
    this.kind = PlayerKind.human,
    this.difficulty = AiDifficulty.medium,
  });

  final PlayerColor color;
  final String name;
  final PlayerKind kind;
  final AiDifficulty difficulty;

  bool get isComputer => kind == PlayerKind.computer;

  PlayerSetup copyWith({PlayerColor? color, String? name, PlayerKind? kind, AiDifficulty? difficulty}) => PlayerSetup(
    color: color ?? this.color,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    difficulty: difficulty ?? this.difficulty,
  );
}

/// Token progress encoding, relative to the owning player's start square:
///  * [kYard] (-1): waiting in the yard
///  * 0..50: on the shared 52-square track (0 = own start square)
///  * 51..55: own home column
///  * [kFinish] (56): reached the centre
const int kYard = -1;
const int kLastTrackProgress = 50;
const int kFinish = 56;
const int kTokensPerPlayer = 4;

/// Immutable snapshot of a player during a game.
class LudoPlayer {
  const LudoPlayer({
    required this.color,
    required this.name,
    required this.kind,
    required this.difficulty,
    required this.tokens,
    this.captures = 0,
    this.timesCaptured = 0,
    this.sixesRolled = 0,
    this.finishRank,
  });

  factory LudoPlayer.fromSetup(PlayerSetup s) => LudoPlayer(
    color: s.color,
    name: s.name,
    kind: s.kind,
    difficulty: s.difficulty,
    tokens: List.filled(kTokensPerPlayer, kYard),
  );

  final PlayerColor color;
  final String name;
  final PlayerKind kind;
  final AiDifficulty difficulty;

  /// Progress of each of the four tokens (see [kYard] / [kFinish]).
  final List<int> tokens;
  final int captures;
  final int timesCaptured;
  final int sixesRolled;

  /// 1-based placement once all tokens are home (or the game ended).
  final int? finishRank;

  bool get isComputer => kind == PlayerKind.computer;
  bool get hasFinished => tokens.every((t) => t == kFinish);
  int get tokensHome => tokens.where((t) => t == kFinish).length;
  int get tokensInYard => tokens.where((t) => t == kYard).length;

  /// Sum of token progress (yard counts as 0); used for tie-break rankings.
  int get totalProgress => tokens.fold(0, (sum, t) => sum + (t < 0 ? 0 : t + 1));

  LudoPlayer copyWith({
    String? name,
    List<int>? tokens,
    int? captures,
    int? timesCaptured,
    int? sixesRolled,
    int? finishRank,
  }) => LudoPlayer(
    color: color,
    name: name ?? this.name,
    kind: kind,
    difficulty: difficulty,
    tokens: tokens ?? this.tokens,
    captures: captures ?? this.captures,
    timesCaptured: timesCaptured ?? this.timesCaptured,
    sixesRolled: sixesRolled ?? this.sixesRolled,
    finishRank: finishRank ?? this.finishRank,
  );

  LudoPlayer withToken(int index, int progress) {
    final next = List<int>.of(tokens);
    next[index] = progress;
    return copyWith(tokens: List.unmodifiable(next));
  }

  Map<String, dynamic> toJson() => {
    'color': color.name,
    'name': name,
    'kind': kind.name,
    'difficulty': difficulty.name,
    'tokens': tokens,
    'captures': captures,
    'timesCaptured': timesCaptured,
    'sixesRolled': sixesRolled,
    if (finishRank != null) 'finishRank': finishRank,
  };

  factory LudoPlayer.fromJson(Map<String, dynamic> json) {
    final tokens = (json['tokens'] as List).map((e) => e as int).toList();
    if (tokens.length != kTokensPerPlayer || tokens.any((t) => t < kYard || t > kFinish)) {
      throw const FormatException('Invalid token data');
    }
    final kindName = json['kind'] as String;
    return LudoPlayer(
      color: PlayerColor.fromName(json['color'] as String),
      name: json['name'] as String,
      kind: PlayerKind.values.firstWhere(
        (k) => k.name == kindName,
        orElse: () => throw FormatException('Unknown player kind: $kindName'),
      ),
      difficulty: AiDifficulty.fromName(json['difficulty'] as String? ?? 'medium'),
      tokens: List.unmodifiable(tokens),
      captures: json['captures'] as int? ?? 0,
      timesCaptured: json['timesCaptured'] as int? ?? 0,
      sixesRolled: json['sixesRolled'] as int? ?? 0,
      finishRank: json['finishRank'] as int?,
    );
  }
}
