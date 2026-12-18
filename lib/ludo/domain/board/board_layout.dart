import '../models/player.dart';
import '../models/player_color.dart';
import 'board_geometry.dart';

/// A point on the 15×15 board grid, in cell units (0..15). Cell `(c, r)` has
/// its centre at `(c + 0.5, r + 0.5)`. Renderers scale this by cell size, so
/// no pixel coordinates are hard-coded in the UI.
class BoardPoint {
  const BoardPoint(this.x, this.y);
  final double x;
  final double y;

  /// Rotates a quarter turn clockwise about the board centre (7.5, 7.5).
  BoardPoint rotateClockwise() => BoardPoint(15 - y, x);

  BoardPoint rotate(int quarterTurns) {
    var p = this;
    for (var i = 0; i < quarterTurns % 4; i++) {
      p = p.rotateClockwise();
    }
    return p;
  }

  @override
  bool operator ==(Object other) => other is BoardPoint && (other.x - x).abs() < 1e-9 && (other.y - y).abs() < 1e-9;

  @override
  int get hashCode => Object.hash(x.toStringAsFixed(4), y.toStringAsFixed(4));

  @override
  String toString() => 'BoardPoint($x, $y)';
}

/// Maps every token location to a grid position.
///
/// Only red's quarter is described; the other colours are the same quarter
/// rotated by 90° steps, which keeps the board perfectly symmetric.
class BoardLayout {
  const BoardLayout._();

  static const int gridSize = 15;

  /// Red's 13 track cells (absolute indices 0..12), as (column, row).
  static const List<(int, int)> _redQuarter = [
    (1, 6), (2, 6), (3, 6), (4, 6), (5, 6), // left arm, top row → right
    (6, 5), (6, 4), (6, 3), (6, 2), (6, 1), (6, 0), // top arm, left column ↑
    (7, 0), (8, 0), // across the top
  ];

  static final List<BoardPoint> _track = [
    for (var q = 0; q < 4; q++)
      for (final (c, r) in _redQuarter) BoardPoint(c + 0.5, r + 0.5).rotate(q),
  ];

  static int _turns(PlayerColor color) => color.index;

  /// Centre of absolute track square [index] (0..51).
  static BoardPoint trackCell(int index) => _track[index % BoardGeometry.trackLength];

  /// Centre of home-column square [step] (1..5) for [color].
  static BoardPoint homeColumnCell(PlayerColor color, int step) {
    assert(step >= 1 && step <= BoardGeometry.homeColumnLength);
    return BoardPoint(step + 0.5, 7.5).rotate(_turns(color));
  }

  /// Resting spot of token [tokenIndex] inside [color]'s yard.
  static BoardPoint yardSpot(PlayerColor color, int tokenIndex) {
    const spots = [BoardPoint(2, 2), BoardPoint(4, 2), BoardPoint(2, 4), BoardPoint(4, 4)];
    return spots[tokenIndex].rotate(_turns(color));
  }

  /// Spot for a finished token inside [color]'s centre triangle.
  static BoardPoint finishSpot(PlayerColor color, int tokenIndex) {
    const spots = [BoardPoint(6.45, 7.05), BoardPoint(6.45, 7.95), BoardPoint(6.9, 7.5), BoardPoint(6.25, 7.5)];
    return spots[tokenIndex].rotate(_turns(color));
  }

  /// Grid position of a token given its relative [progress].
  static BoardPoint tokenPosition(PlayerColor color, int tokenIndex, int progress) {
    if (progress == kYard) return yardSpot(color, tokenIndex);
    if (progress == kFinish) return finishSpot(color, tokenIndex);
    if (progress > kLastTrackProgress) {
      return homeColumnCell(color, progress - kLastTrackProgress);
    }
    return trackCell(BoardGeometry.trackIndex(color, progress)!);
  }

  /// Clockwise quarter turns that bring [color]'s yard to the bottom-right
  /// corner, where the person holding the phone sits.
  static int viewTurnsFor(PlayerColor color) => (PlayerColor.yellow.index - color.index) % 4;

  /// The arrow square where [color] turns off the track into its home column.
  static int homeEntryTrackIndex(PlayerColor color) => BoardGeometry.trackIndex(color, kLastTrackProgress)!;
}
