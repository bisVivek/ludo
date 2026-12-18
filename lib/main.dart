import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'app_scope.dart';
import 'core/services/audio_service.dart';
import 'core/services/haptics_service.dart';
import 'core/storage/key_value_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF07102A),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  KeyValueStore store;
  try {
    store = await SharedPreferencesStore.open();
  } catch (e) {
    // Storage should never be unavailable, but the game must still be playable.
    debugPrint('Local storage unavailable, using memory: $e');
    store = MemoryStore();
  }

  final audio = PooledAudioService();
  final services = AppServices(store: store, audio: audio, haptics: HapticsService());
  unawaited(audio.init());

  runApp(LudoApp(services: services));
}
