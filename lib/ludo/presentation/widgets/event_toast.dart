import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../application/game_controller.dart';
import 'ludo_colors.dart';

/// Pops up a short message for each new [GameEvent], then fades it away.
class EventToast extends StatefulWidget {
  const EventToast({super.key, required this.event});
  final GameEvent? event;

  @override
  State<EventToast> createState() => _EventToastState();
}

class _EventToastState extends State<EventToast> {
  GameEvent? _shown;
  Timer? _hide;

  @override
  void didUpdateWidget(EventToast old) {
    super.didUpdateWidget(old);
    final e = widget.event;
    if (e != null && e.id != old.event?.id) {
      _shown = e;
      _hide?.cancel();
      _hide = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _shown = null);
      });
    }
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  IconData _icon(GameEventKind k) => switch (k) {
    GameEventKind.capture => Icons.bolt_rounded,
    GameEventKind.home => Icons.home_rounded,
    GameEventKind.bonus => Icons.replay_rounded,
    GameEventKind.sixes => Icons.block_rounded,
    GameEventKind.noMoves => Icons.hourglass_empty_rounded,
    GameEventKind.finished => Icons.emoji_events_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final e = _shown;
    return IgnorePointer(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(anim), child: child),
        ),
        child: e == null
            ? const SizedBox.shrink(key: ValueKey('none'))
            : Container(
                key: ValueKey(e.id),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.backgroundBottom.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: (e.color?.light ?? AppColors.gold), width: 2),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 14)],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_icon(e.kind), color: e.color?.light ?? AppColors.gold, size: 22),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(e.text, style: AppText.title(18), textAlign: TextAlign.center),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
