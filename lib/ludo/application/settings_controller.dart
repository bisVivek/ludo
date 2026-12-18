import 'package:flutter/foundation.dart';

import '../../core/services/audio_service.dart';
import '../../core/services/haptics_service.dart';
import '../data/settings_repository.dart';

/// Holds the user's settings and pushes changes to the services that use them.
class SettingsController extends ChangeNotifier {
  SettingsController({required SettingsRepository repository, required this.audio, required this.haptics})
    : _repository = repository,
      _settings = repository.load() {
    _apply();
  }

  final SettingsRepository _repository;
  final AudioService audio;
  final HapticsService haptics;
  AppSettings _settings;

  AppSettings get settings => _settings;

  Future<void> update(AppSettings next) async {
    _settings = next;
    _apply();
    notifyListeners();
    await _repository.save(next);
  }

  Future<void> reset() => update(const AppSettings());

  void _apply() {
    audio.enabled = _settings.soundEnabled;
    haptics.enabled = _settings.vibrationEnabled;
  }
}
