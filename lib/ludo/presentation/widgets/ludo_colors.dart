import 'package:flutter/material.dart';

import '../../domain/models/player_color.dart';

/// Visual palette for each seat. Domain colours stay UI-agnostic; this is the
/// single place that maps them to pixels.
extension LudoPalette on PlayerColor {
  Color get base => switch (this) {
    PlayerColor.red => const Color(0xFFE63946),
    PlayerColor.green => const Color(0xFF22B573),
    PlayerColor.yellow => const Color(0xFFF4B400),
    PlayerColor.blue => const Color(0xFF2F80ED),
  };

  Color get light => switch (this) {
    PlayerColor.red => const Color(0xFFFF7A84),
    PlayerColor.green => const Color(0xFF63E3A6),
    PlayerColor.yellow => const Color(0xFFFFD95C),
    PlayerColor.blue => const Color(0xFF7DB4FF),
  };

  Color get dark => switch (this) {
    PlayerColor.red => const Color(0xFFA51C2A),
    PlayerColor.green => const Color(0xFF157A4C),
    PlayerColor.yellow => const Color(0xFFB57F00),
    PlayerColor.blue => const Color(0xFF1B54A8),
  };

  /// Soft tint used for yard token spots.
  Color get tint => Color.lerp(base, Colors.white, 0.78)!;
}
