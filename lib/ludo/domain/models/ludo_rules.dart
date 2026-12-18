/// Configurable rule set. Every rule variation the engine supports is a field
/// here, so new variants only need a new preset rather than engine changes.
class LudoRules {
  const LudoRules({
    this.entryRolls = const {6},
    this.extraTurnOnSix = true,
    this.maxConsecutiveSixes = 3,
    this.extraTurnOnCapture = true,
    this.extraTurnOnHome = true,
    this.safeStartSquares = true,
    this.safeStarSquares = true,
    this.blockades = false,
    this.exactRollToFinish = true,
    this.playForAllPlacements = true,
    this.endWhenOnlyComputersRemain = true,
  });

  /// Dice values that release a token from the yard onto its start square.
  final Set<int> entryRolls;

  /// Rolling a six grants another roll.
  final bool extraTurnOnSix;

  /// Rolling this many sixes in a row forfeits the turn. `0` disables the rule.
  final int maxConsecutiveSixes;

  /// Capturing an opponent grants another roll.
  final bool extraTurnOnCapture;

  /// Bringing a token to the finish grants another roll.
  final bool extraTurnOnHome;

  /// Each colour's start square protects tokens from capture.
  final bool safeStartSquares;

  /// The star squares (8 squares past each start) protect tokens from capture.
  final bool safeStarSquares;

  /// Two or more tokens of one colour on a track square form a blockade that
  /// opponents can neither land on nor pass.
  final bool blockades;

  /// A token needs the exact roll to reach the finish. When false, a roll that
  /// overshoots still finishes the token.
  final bool exactRollToFinish;

  /// Keep playing after the first winner until every placement is decided.
  /// When false the game ends as soon as one player brings all tokens home.
  final bool playForAllPlacements;

  /// End the game once every human has finished, ranking remaining computer
  /// players by progress (saves the human from watching bots play out).
  final bool endWhenOnlyComputersRemain;

  static const classic = LudoRules();

  /// A gentler variant: entry on 1 or 6, no three-sixes penalty.
  static const casual = LudoRules(entryRolls: {1, 6}, maxConsecutiveSixes: 0);

  LudoRules copyWith({
    Set<int>? entryRolls,
    bool? extraTurnOnSix,
    int? maxConsecutiveSixes,
    bool? extraTurnOnCapture,
    bool? extraTurnOnHome,
    bool? safeStartSquares,
    bool? safeStarSquares,
    bool? blockades,
    bool? exactRollToFinish,
    bool? playForAllPlacements,
    bool? endWhenOnlyComputersRemain,
  }) {
    return LudoRules(
      entryRolls: entryRolls ?? this.entryRolls,
      extraTurnOnSix: extraTurnOnSix ?? this.extraTurnOnSix,
      maxConsecutiveSixes: maxConsecutiveSixes ?? this.maxConsecutiveSixes,
      extraTurnOnCapture: extraTurnOnCapture ?? this.extraTurnOnCapture,
      extraTurnOnHome: extraTurnOnHome ?? this.extraTurnOnHome,
      safeStartSquares: safeStartSquares ?? this.safeStartSquares,
      safeStarSquares: safeStarSquares ?? this.safeStarSquares,
      blockades: blockades ?? this.blockades,
      exactRollToFinish: exactRollToFinish ?? this.exactRollToFinish,
      playForAllPlacements: playForAllPlacements ?? this.playForAllPlacements,
      endWhenOnlyComputersRemain: endWhenOnlyComputersRemain ?? this.endWhenOnlyComputersRemain,
    );
  }

  Map<String, dynamic> toJson() => {
    'entryRolls': (entryRolls.toList()..sort()),
    'extraTurnOnSix': extraTurnOnSix,
    'maxConsecutiveSixes': maxConsecutiveSixes,
    'extraTurnOnCapture': extraTurnOnCapture,
    'extraTurnOnHome': extraTurnOnHome,
    'safeStartSquares': safeStartSquares,
    'safeStarSquares': safeStarSquares,
    'blockades': blockades,
    'exactRollToFinish': exactRollToFinish,
    'playForAllPlacements': playForAllPlacements,
    'endWhenOnlyComputersRemain': endWhenOnlyComputersRemain,
  };

  /// Lenient parser: missing fields fall back to the classic defaults so that
  /// saves from older versions still load. Malformed values throw.
  factory LudoRules.fromJson(Map<String, dynamic> json) {
    const d = LudoRules.classic;
    final rolls = json['entryRolls'];
    Set<int> entry = d.entryRolls;
    if (rolls != null) {
      entry = (rolls as List).map((e) => e as int).toSet();
      if (entry.isEmpty || entry.any((v) => v < 1 || v > 6)) {
        throw const FormatException('Invalid entry rolls');
      }
    }
    final maxSixes = json['maxConsecutiveSixes'] as int? ?? d.maxConsecutiveSixes;
    if (maxSixes < 0) throw const FormatException('Invalid maxConsecutiveSixes');
    return LudoRules(
      entryRolls: entry,
      extraTurnOnSix: json['extraTurnOnSix'] as bool? ?? d.extraTurnOnSix,
      maxConsecutiveSixes: maxSixes,
      extraTurnOnCapture: json['extraTurnOnCapture'] as bool? ?? d.extraTurnOnCapture,
      extraTurnOnHome: json['extraTurnOnHome'] as bool? ?? d.extraTurnOnHome,
      safeStartSquares: json['safeStartSquares'] as bool? ?? d.safeStartSquares,
      safeStarSquares: json['safeStarSquares'] as bool? ?? d.safeStarSquares,
      blockades: json['blockades'] as bool? ?? d.blockades,
      exactRollToFinish: json['exactRollToFinish'] as bool? ?? d.exactRollToFinish,
      playForAllPlacements: json['playForAllPlacements'] as bool? ?? d.playForAllPlacements,
      endWhenOnlyComputersRemain: json['endWhenOnlyComputersRemain'] as bool? ?? d.endWhenOnlyComputersRemain,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LudoRules &&
      other.entryRolls.length == entryRolls.length &&
      other.entryRolls.containsAll(entryRolls) &&
      other.extraTurnOnSix == extraTurnOnSix &&
      other.maxConsecutiveSixes == maxConsecutiveSixes &&
      other.extraTurnOnCapture == extraTurnOnCapture &&
      other.extraTurnOnHome == extraTurnOnHome &&
      other.safeStartSquares == safeStartSquares &&
      other.safeStarSquares == safeStarSquares &&
      other.blockades == blockades &&
      other.exactRollToFinish == exactRollToFinish &&
      other.playForAllPlacements == playForAllPlacements &&
      other.endWhenOnlyComputersRemain == endWhenOnlyComputersRemain;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(entryRolls),
    extraTurnOnSix,
    maxConsecutiveSixes,
    extraTurnOnCapture,
    extraTurnOnHome,
    safeStartSquares,
    safeStarSquares,
    blockades,
    exactRollToFinish,
    playForAllPlacements,
    endWhenOnlyComputersRemain,
  );
}
