import '../models/ludo_rules.dart';
import '../models/player.dart';
import '../models/player_color.dart';

/// Pure topology of the Ludo track: how relative token progress maps onto the
/// shared 52-square loop, and which squares are safe.
class BoardGeometry {
  const BoardGeometry._();

  static const int trackLength = 52;
  static const int squaresPerQuarter = 13;
  static const int homeColumnLength = 5;

  /// Star squares sit this many squares past each colour's start square.
  static const int starOffset = 8;

  /// Absolute track index of a colour's start square.
  static int startIndex(PlayerColor color) => color.index * squaresPerQuarter;

  /// Absolute track index for a relative [progress], or `null` when the token
  /// is not on the shared track (yard, home column, finish).
  static int? trackIndex(PlayerColor color, int progress) {
    if (progress < 0 || progress > kLastTrackProgress) return null;
    return (startIndex(color) + progress) % trackLength;
  }

  static bool isStartSquare(int trackIndex) => trackIndex % squaresPerQuarter == 0;

  static bool isStarSquare(int trackIndex) => trackIndex % squaresPerQuarter == starOffset;

  static bool isSafeSquare(int trackIndex, LudoRules rules) =>
      (rules.safeStartSquares && isStartSquare(trackIndex)) || (rules.safeStarSquares && isStarSquare(trackIndex));

  /// Number of forward steps for [color] to travel from relative progress
  /// [from] to the absolute [targetTrackIndex] while staying on the track, or
  /// `null` if the target is behind it or past its home-column turn-off.
  static int? stepsToReach(PlayerColor color, int from, int targetTrackIndex) {
    if (from < 0 || from > kLastTrackProgress) return null;
    final target = (targetTrackIndex - startIndex(color)) % trackLength;
    final steps = target - from;
    if (steps <= 0 || target > kLastTrackProgress) return null;
    return steps;
  }
}
