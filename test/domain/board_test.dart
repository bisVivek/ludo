import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_offline/ludo/domain/board/board_geometry.dart';
import 'package:ludo_offline/ludo/domain/board/board_layout.dart';
import 'package:ludo_offline/ludo/domain/models/ludo_rules.dart';
import 'package:ludo_offline/ludo/domain/models/player.dart';
import 'package:ludo_offline/ludo/domain/models/player_color.dart';

void main() {
  group('BoardLayout', () {
    test('track has 52 distinct cells inside the cross', () {
      final cells = {for (var i = 0; i < 52; i++) BoardLayout.trackCell(i)};
      expect(cells.length, 52);
      for (final c in cells) {
        final col = c.x.floor(), row = c.y.floor();
        final inCross = (col >= 6 && col <= 8) || (row >= 6 && row <= 8);
        expect(inCross, isTrue, reason: '$c is outside the cross');
        expect(col == 7 && row == 7, isFalse);
      }
    });

    test('consecutive track cells are neighbours (diagonal only at inner corners)', () {
      for (var i = 0; i < 52; i++) {
        final a = BoardLayout.trackCell(i), b = BoardLayout.trackCell(i + 1);
        final dx = (a.x - b.x).abs(), dy = (a.y - b.y).abs();
        expect(dx <= 1 && dy <= 1 && dx + dy > 0, isTrue, reason: 'gap between $i and ${i + 1}');
      }
    });

    test('start squares sit next to the right yard', () {
      expect(BoardLayout.trackCell(0), const BoardPoint(1.5, 6.5));
      expect(BoardLayout.trackCell(13), const BoardPoint(8.5, 1.5));
      expect(BoardLayout.trackCell(26), const BoardPoint(13.5, 8.5));
      expect(BoardLayout.trackCell(39), const BoardPoint(6.5, 13.5));
    });

    test('home column continues from the home-entry square toward the centre', () {
      for (final color in PlayerColor.values) {
        final entry = BoardLayout.tokenPosition(color, 0, kLastTrackProgress);
        final first = BoardLayout.homeColumnCell(color, 1);
        expect((entry.x - first.x).abs() + (entry.y - first.y).abs(), closeTo(1, 1e-9));
        final last = BoardLayout.homeColumnCell(color, 5);
        // Last home square borders the 3×3 centre.
        expect(last.x >= 5 && last.x <= 10 && last.y >= 5 && last.y <= 10, isTrue);
      }
    });

    test('yard spots are unique and inside the owning corner', () {
      final all = <BoardPoint>{};
      for (final color in PlayerColor.values) {
        for (var i = 0; i < 4; i++) {
          final p = BoardLayout.yardSpot(color, i);
          all.add(p);
          final left = p.x < 6, top = p.y < 6;
          switch (color) {
            case PlayerColor.red:
              expect(left && top, isTrue);
            case PlayerColor.green:
              expect(!left && top, isTrue);
            case PlayerColor.yellow:
              expect(!left && !top, isTrue);
            case PlayerColor.blue:
              expect(left && !top, isTrue);
          }
        }
      }
      expect(all.length, 16);
    });

    test('view turns bring each colour\'s yard to the bottom-right', () {
      for (final color in PlayerColor.values) {
        final turns = BoardLayout.viewTurnsFor(color);
        expect(turns, inInclusiveRange(0, 3));
        // Yard spot (2, 2) is in the top-left 6×6 corner before turning.
        final spot = BoardLayout.yardSpot(color, 0).rotate(turns);
        expect(spot.x, greaterThan(9), reason: color.name);
        expect(spot.y, greaterThan(9), reason: color.name);
      }
      expect(BoardLayout.viewTurnsFor(PlayerColor.yellow), 0);
    });
  });

  group('BoardGeometry', () {
    test('relative progress maps to absolute track index per colour', () {
      expect(BoardGeometry.trackIndex(PlayerColor.red, 0), 0);
      expect(BoardGeometry.trackIndex(PlayerColor.green, 0), 13);
      expect(BoardGeometry.trackIndex(PlayerColor.blue, 20), (39 + 20) % 52);
      expect(BoardGeometry.trackIndex(PlayerColor.red, 51), isNull);
      expect(BoardGeometry.trackIndex(PlayerColor.red, kYard), isNull);
    });

    test('safe squares follow the rules', () {
      const rules = LudoRules.classic;
      for (final i in [0, 8, 13, 21, 26, 34, 39, 47]) {
        expect(BoardGeometry.isSafeSquare(i, rules), isTrue, reason: '$i');
      }
      expect(BoardGeometry.isSafeSquare(5, rules), isFalse);
      final noStars = rules.copyWith(safeStarSquares: false);
      expect(BoardGeometry.isSafeSquare(8, noStars), isFalse);
      expect(BoardGeometry.isSafeSquare(0, noStars), isTrue);
    });

    test('stepsToReach respects the home-column turn-off', () {
      // Red at progress 48 (abs 48) cannot reach abs 2 — it turns home at 50.
      expect(BoardGeometry.stepsToReach(PlayerColor.red, 48, 2), isNull);
      expect(BoardGeometry.stepsToReach(PlayerColor.red, 48, 50), 2);
      // Green at progress 45 (abs 6) reaches abs 10 in 4.
      expect(BoardGeometry.stepsToReach(PlayerColor.green, 45, 6), isNull);
      expect(BoardGeometry.stepsToReach(PlayerColor.green, 40, 6), 5);
    });
  });
}
