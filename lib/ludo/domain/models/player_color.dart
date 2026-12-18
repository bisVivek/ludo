/// The four seats of a Ludo board, listed in clockwise turn order.
///
/// Each colour owns a fixed corner of the board:
/// red = top-left, green = top-right, yellow = bottom-right, blue = bottom-left.
enum PlayerColor {
  red,
  green,
  yellow,
  blue;

  String get label => switch (this) {
    PlayerColor.red => 'Red',
    PlayerColor.green => 'Green',
    PlayerColor.yellow => 'Yellow',
    PlayerColor.blue => 'Blue',
  };

  static PlayerColor fromName(String name) => PlayerColor.values.firstWhere(
    (c) => c.name == name,
    orElse: () => throw FormatException('Unknown player colour: $name'),
  );
}
