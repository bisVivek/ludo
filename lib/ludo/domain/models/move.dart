import 'player.dart';
import 'player_color.dart';

/// Identifies one token on the board.
class TokenRef {
  const TokenRef(this.color, this.index);
  final PlayerColor color;
  final int index;

  @override
  bool operator ==(Object other) => other is TokenRef && other.color == color && other.index == index;

  @override
  int get hashCode => Object.hash(color, index);

  @override
  String toString() => '${color.name}#$index';
}

/// An opponent token sent back to its yard by a move.
class Capture {
  const Capture({required this.token, required this.fromProgress});
  final TokenRef token;
  final int fromProgress;
}

/// A legal move, fully described before it is applied, so the UI can animate
/// it and the AI can evaluate it without touching the engine.
class Move {
  const Move({required this.token, required this.from, required this.to, required this.dice, this.captures = const []});

  final TokenRef token;
  final int from;
  final int to;
  final int dice;
  final List<Capture> captures;

  bool get isEntry => from == kYard;
  bool get reachesFinish => to == kFinish;
  bool get entersHomeColumn => from <= kLastTrackProgress && to > kLastTrackProgress;
  bool get isCapture => captures.isNotEmpty;

  /// Every progress value the token passes through, ending at [to].
  /// An entry move is a single step onto the start square.
  List<int> get path => isEntry ? const [0] : [for (var p = from + 1; p <= to; p++) p];

  @override
  String toString() => 'Move($token $from→$to, dice $dice)';
}
