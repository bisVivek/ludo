import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/storage/key_value_store.dart';
import '../domain/models/ludo_rules.dart';
import '../domain/models/player.dart';

enum GameSpeed {
  relaxed,
  normal,
  fast;

  String get label => switch (this) {
    GameSpeed.relaxed => 'Relaxed',
    GameSpeed.normal => 'Normal',
    GameSpeed.fast => 'Fast',
  };

  /// Multiplier applied to every gameplay delay and animation.
  double get factor => switch (this) {
    GameSpeed.relaxed => 1.35,
    GameSpeed.normal => 1.0,
    GameSpeed.fast => 0.6,
  };
}

@immutable
class AppSettings {
  const AppSettings({
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.speed = GameSpeed.normal,
    this.autoMoveSingleOption = true,
    this.playerName = 'You',
    this.difficulty = AiDifficulty.medium,
    this.rules = LudoRules.classic,
    this.board3d = false,
    this.avatarIcon = 0,
    this.avatarColor = 0,
  });

  final bool soundEnabled;
  final bool vibrationEnabled;
  final GameSpeed speed;

  /// Play the move automatically when only one distinct move is possible.
  final bool autoMoveSingleOption;
  final String playerName;
  final AiDifficulty difficulty;

  /// House rules applied to newly started games.
  final LudoRules rules;

  /// Show the board tilted in perspective with standing pawns.
  final bool board3d;

  /// Profile avatar: index into the avatar icon and colour palettes.
  final int avatarIcon;
  final int avatarColor;

  AppSettings copyWith({
    bool? soundEnabled,
    bool? vibrationEnabled,
    GameSpeed? speed,
    bool? autoMoveSingleOption,
    String? playerName,
    AiDifficulty? difficulty,
    LudoRules? rules,
    bool? board3d,
    int? avatarIcon,
    int? avatarColor,
  }) => AppSettings(
    soundEnabled: soundEnabled ?? this.soundEnabled,
    vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
    speed: speed ?? this.speed,
    autoMoveSingleOption: autoMoveSingleOption ?? this.autoMoveSingleOption,
    playerName: playerName ?? this.playerName,
    difficulty: difficulty ?? this.difficulty,
    rules: rules ?? this.rules,
    board3d: board3d ?? this.board3d,
    avatarIcon: avatarIcon ?? this.avatarIcon,
    avatarColor: avatarColor ?? this.avatarColor,
  );

  Map<String, dynamic> toJson() => {
    'soundEnabled': soundEnabled,
    'vibrationEnabled': vibrationEnabled,
    'speed': speed.name,
    'autoMoveSingleOption': autoMoveSingleOption,
    'playerName': playerName,
    'difficulty': difficulty.name,
    'rules': rules.toJson(),
    'board3d': board3d,
    'avatarIcon': avatarIcon,
    'avatarColor': avatarColor,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    const d = AppSettings();
    final speedName = json['speed'] as String?;
    final name = (json['playerName'] as String?)?.trim();
    return AppSettings(
      soundEnabled: json['soundEnabled'] as bool? ?? d.soundEnabled,
      vibrationEnabled: json['vibrationEnabled'] as bool? ?? d.vibrationEnabled,
      speed: GameSpeed.values.firstWhere((s) => s.name == speedName, orElse: () => d.speed),
      autoMoveSingleOption: json['autoMoveSingleOption'] as bool? ?? d.autoMoveSingleOption,
      playerName: (name == null || name.isEmpty) ? d.playerName : name,
      difficulty: json['difficulty'] is String ? AiDifficulty.fromName(json['difficulty'] as String) : d.difficulty,
      rules: json['rules'] is Map ? LudoRules.fromJson(Map<String, dynamic>.from(json['rules'] as Map)) : d.rules,
      board3d: json['board3d'] as bool? ?? d.board3d,
      avatarIcon: (json['avatarIcon'] as int? ?? d.avatarIcon).clamp(0, 99),
      avatarColor: (json['avatarColor'] as int? ?? d.avatarColor).clamp(0, 99),
    );
  }
}

class SettingsRepository {
  SettingsRepository(this._store);

  static const _key = 'ludo.settings';
  final KeyValueStore _store;

  AppSettings load() {
    final raw = _store.getString(_key);
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Resetting unreadable settings: $e');
      return const AppSettings();
    }
  }

  Future<void> save(AppSettings settings) => _store.setString(_key, jsonEncode(settings.toJson()));
}
