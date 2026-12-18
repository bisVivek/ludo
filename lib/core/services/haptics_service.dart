import 'package:flutter/services.dart';

enum HapticKind { selection, light, medium, heavy }

/// Thin wrapper over platform haptics so they respect the user's setting and
/// can be swapped out in tests.
class HapticsService {
  HapticsService({this.enabled = true});

  bool enabled;

  void trigger(HapticKind kind) {
    if (!enabled) return;
    switch (kind) {
      case HapticKind.selection:
        HapticFeedback.selectionClick();
      case HapticKind.light:
        HapticFeedback.lightImpact();
      case HapticKind.medium:
        HapticFeedback.mediumImpact();
      case HapticKind.heavy:
        HapticFeedback.heavyImpact();
    }
  }
}
