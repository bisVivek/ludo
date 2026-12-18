import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

enum Sfx {
  dice('dice.wav', 2),
  step('step.wav', 3),
  enter('enter.wav', 1),
  capture('capture.wav', 1),
  home('home.wav', 1),
  win('win.wav', 1),
  turn('turn.wav', 1),
  tap('tap.wav', 2),
  noMove('no_move.wav', 1);

  const Sfx(this.file, this.voices);
  final String file;

  /// How many overlapping instances may play at once.
  final int voices;
}

abstract interface class AudioService {
  bool get enabled;
  set enabled(bool value);
  Future<void> init();
  void play(Sfx sfx);
  Future<void> dispose();
}

/// No-op implementation for tests and platforms without audio.
class SilentAudioService implements AudioService {
  @override
  bool enabled = false;

  final List<Sfx> played = [];

  @override
  Future<void> init() async {}

  @override
  void play(Sfx sfx) {
    if (enabled) played.add(sfx);
  }

  @override
  Future<void> dispose() async {}
}

/// Low-latency sound effects using pre-warmed [AudioPool]s. Mixes with other
/// apps' audio rather than stealing focus, and never throws into game code.
class PooledAudioService implements AudioService {
  PooledAudioService({this.enabled = true});

  @override
  bool enabled;

  final Map<Sfx, AudioPool> _pools = {};
  bool _initialised = false;

  @override
  Future<void> init() async {
    if (_initialised) return;
    _initialised = true;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
      );
    } catch (e) {
      debugPrint('Audio context unavailable: $e');
    }
    for (final sfx in Sfx.values) {
      try {
        _pools[sfx] = await AudioPool.createFromAsset(path: 'sounds/${sfx.file}', maxPlayers: sfx.voices);
      } catch (e) {
        debugPrint('Could not load ${sfx.file}: $e');
      }
    }
  }

  @override
  void play(Sfx sfx) {
    if (!enabled) return;
    final pool = _pools[sfx];
    if (pool == null) return;
    pool.start(volume: sfx == Sfx.step ? 0.6 : 1.0).catchError((Object e) {
      debugPrint('Sound ${sfx.name} failed: $e');
      return () async {};
    });
  }

  @override
  Future<void> dispose() async {
    for (final pool in _pools.values) {
      await pool.dispose();
    }
    _pools.clear();
  }
}
