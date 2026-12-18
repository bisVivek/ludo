import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../application/game_controller.dart';
import 'common.dart';
import 'ludo_colors.dart';

/// Pops up a short banner for each new [GameEvent], then fades it away.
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
        duration: const Duration(milliseconds: 320),
        switchInCurve: Curves.elasticOut,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(scale: Tween(begin: 0.6, end: 1.0).animate(anim), child: child),
        ),
        child: e == null
            ? const SizedBox.shrink(key: ValueKey('none'))
            : Container(
                key: ValueKey(e.id),
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.fromLTRB(10, 8, 20, 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.purpleLight, AppColors.purple],
                  ),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 6)),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: e.color?.base ?? AppColors.gold,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Icon(_icon(e.kind), color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Flexible(child: OutlinedText(e.text, size: 19, stroke: AppColors.purpleEdge, depth: 1.5)),
                  ],
                ),
              ),
      ),
    );
  }
}
