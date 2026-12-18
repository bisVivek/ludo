import 'dart:math';

/// Source of dice values. Injected so games are reproducible in tests.
abstract interface class Dice {
  /// Returns a value in 1..6.
  int roll();
}

/// Fair six-sided die backed by [Random] (secure by default).
class RandomDice implements Dice {
  RandomDice([Random? random]) : _random = random ?? Random.secure();

  /// Deterministic die for replays and tests.
  RandomDice.seeded(int seed) : _random = Random(seed);

  final Random _random;

  @override
  int roll() => _random.nextInt(6) + 1;
}

/// Plays back a fixed sequence of values, then repeats the last one.
class ScriptedDice implements Dice {
  ScriptedDice(List<int> values) : _values = List.of(values) {
    if (_values.isEmpty || _values.any((v) => v < 1 || v > 6)) {
      throw ArgumentError('Scripted dice values must be 1..6');
    }
  }

  final List<int> _values;
  int _next = 0;

  @override
  int roll() {
    final v = _values[_next < _values.length ? _next : _values.length - 1];
    _next++;
    return v;
  }
}
