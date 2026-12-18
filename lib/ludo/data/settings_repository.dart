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

  AppSettings copyWith({
    bool? soundEnabled,
    bool? vibrationEnabled,
    GameSpeed? speed,
    bool? autoMoveSingleOption,
    String? playerName,
    AiDifficulty? difficulty,
    LudoRules? rules,
  }) => AppSettings(
    soundEnabled: soundEnabled ?? this.soundEnabled,
    vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
    speed: speed ?? this.speed,
    autoMoveSingleOption: autoMoveSingleOption ?? this.autoMoveSingleOption,
    playerName: playerName ?? this.playerName,
    difficulty: difficulty ?? this.difficulty,
    rules: rules ?? this.rules,
  );

  Map<String, dynamic> toJson() => {
    'soundEnabled': soundEnabled,
    'vibrationEnabled': vibrationEnabled,
    'speed': speed.name,
    'autoMoveSingleOption': autoMoveSingleOption,
    'playerName': playerName,
    'difficulty': difficulty.name,
    'rules': rules.toJson(),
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
