import 'package:flutter/widgets.dart';

import 'core/services/audio_service.dart';
import 'core/services/haptics_service.dart';
import 'core/storage/key_value_store.dart';
import 'ludo/application/settings_controller.dart';
import 'ludo/data/game_repository.dart';
import 'ludo/data/settings_repository.dart';
import 'ludo/data/stats_repository.dart';
import 'ludo/domain/ai/ludo_ai.dart';
import 'ludo/domain/engine/dice.dart';

/// Composition root: every long-lived dependency, created once at start-up.
class AppServices {
  AppServices({
    required KeyValueStore store,
    required this.audio,
    required this.haptics,
    Dice Function()? createDice,
    LudoAi Function()? createAi,
  }) : games = GameRepository(store),
       stats = StatsRepository(store),
       createDice = createDice ?? RandomDice.new,
       createAi = createAi ?? LudoAi.new {
    settings = SettingsController(repository: SettingsRepository(store), audio: audio, haptics: haptics);
  }

  final AudioService audio;
  final HapticsService haptics;
  final GameRepository games;
  final StatsRepository stats;
  late final SettingsController settings;
  final Dice Function() createDice;
  final LudoAi Function() createAi;

  void tapFeedback() {
    audio.play(Sfx.tap);
    haptics.trigger(HapticKind.selection);
  }
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope missing above $context');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}
