import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_offline/ludo/domain/engine/dice.dart';

void main() {
  test('random dice only produce 1..6 and cover every face', () {
    final dice = RandomDice.seeded(42);
    final counts = List.filled(7, 0);
    for (var i = 0; i < 6000; i++) {
      final v = dice.roll();
      expect(v, inInclusiveRange(1, 6));
      counts[v]++;
    }
    // Roughly uniform: each face within ±20% of the expected 1000.
    for (var face = 1; face <= 6; face++) {
      expect(counts[face], inInclusiveRange(800, 1200), reason: 'face $face');
    }
  });

  test('seeded dice are reproducible', () {
    final a = RandomDice.seeded(7), b = RandomDice.seeded(7);
    expect(List.generate(20, (_) => a.roll()), List.generate(20, (_) => b.roll()));
  });

  test('secure dice produce valid values', () {
    final dice = RandomDice();
    for (var i = 0; i < 200; i++) {
      expect(dice.roll(), inInclusiveRange(1, 6));
    }
  });

  test('scripted dice replay values then repeat the last', () {
    final dice = ScriptedDice([6, 3]);
    expect([dice.roll(), dice.roll(), dice.roll()], [6, 3, 3]);
    expect(() => ScriptedDice([0]), throwsArgumentError);
    expect(() => ScriptedDice([]), throwsArgumentError);
  });
}
