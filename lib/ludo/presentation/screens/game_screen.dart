import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../application/game_controller.dart';
import '../../application/game_factory.dart';
import '../../domain/models/game_state.dart';
import '../../domain/models/player_color.dart';
import '../widgets/common.dart';
import '../widgets/confetti.dart';
import '../widgets/event_toast.dart';
import '../widgets/ludo_board_view.dart';
import '../widgets/ludo_colors.dart';
import '../widgets/player_panel.dart';
import 'how_to_play_screen.dart';
import 'result_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.initial});

  final GameState initial;

  static Route<void> route(GameState state) => PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (_, _, _) => GameScreen(initial: state),
    transitionsBuilder: (_, anim, _, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(
        scale: Tween(begin: 1.04, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
        child: child,
      ),
    ),
  );

  @override
  State<GameScreen> createState() => _GameScreenState();
}

enum _MenuAction { resume, restart, rules, home }

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  GameController? _controller;
  bool _leaving = false;

  GameController get c => _controller!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final services = AppScope.of(context);
    final settings = services.settings.settings;
    _controller = GameController(
      initial: widget.initial,
      dice: services.createDice(),
      ai: services.createAi(),
      games: services.games,
      stats: services.stats,
      audio: services.audio,
      haptics: services.haptics,
      timings: GameTimings.forSpeed(settings.speed),
      autoMoveSingleOption: settings.autoMoveSingleOption,
      onGameOver: _showResults,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) c.start();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final background = state != AppLifecycleState.resumed;
    _controller?.setBackgrounded(background);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  void _showResults(GameState finished) {
    if (!mounted || _leaving) return;
    _leaving = true;
    Navigator.of(context).pushReplacement(ResultScreen.route(finished));
  }

  Future<void> _openMenu() async {
    if (_leaving || c.state.isFinished) return;
    c.pause();
    final action = await showGeneralDialog<_MenuAction>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close menu',
      barrierColor: Colors.black.withValues(alpha: 0.6),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => const _PauseMenu(),
      transitionBuilder: (_, anim, _, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(begin: 0.9, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack)),
          child: child,
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case null:
      case _MenuAction.resume:
        c.resume();
      case _MenuAction.rules:
        await Navigator.of(context).push(HowToPlayScreen.route(rules: c.state.rules));
        if (mounted) c.resume();
      case _MenuAction.restart:
        final ok = await _confirm('Restart game?', 'The current game will be lost.');
        if (!mounted) return;
        if (!ok) {
          c.resume();
          return;
        }
        _leaving = true;
        await c.discard();
        if (!mounted) return;
        Navigator.of(context).pushReplacement(GameScreen.route(GameFactory.rematch(c.state)));
      case _MenuAction.home:
        _leaving = true;
        await c.saveNow();
        if (mounted) Navigator.of(context).pop();
    }
  }

  Future<bool> _confirm(String title, String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(title, style: AppText.title(24)),
        content: Text(message, style: const TextStyle(color: AppColors.textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Restart')),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _openMenu();
      },
      child: Scaffold(
        body: GameBackground(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                const topBar = 56.0, status = 46.0, gap = 10.0;
                final w = box.maxWidth, h = box.maxHeight;
                final panel = (w * 0.19).clamp(64.0, 100.0);
                final available = h - topBar - status - panel * 2 - gap * 5;
                final board = max(200.0, min(w - 20, available)).toDouble();
                final rowWidth = max(board, min(w - 20, 520.0)).toDouble();
                return Stack(
                  children: [
                    Column(
                      children: [
                        SizedBox(
                          height: topBar,
                          child: ListenableBuilder(
                            listenable: AppScope.of(context).settings,
                            builder: (_, _) => _TopBar(controller: c, onMenu: _openMenu),
                          ),
                        ),
                        const Spacer(),
                        _PanelRow(controller: c, width: rowWidth, height: panel, top: true),
                        const SizedBox(height: gap),
                        LudoBoardView(controller: c, size: board),
                        const SizedBox(height: gap),
                        _PanelRow(controller: c, width: rowWidth, height: panel, top: false),
                        const Spacer(),
                        SizedBox(
                          height: status,
                          child: _StatusBar(controller: c),
                        ),
                      ],
                    ),
                    Positioned.fill(
                      child: Align(
                        alignment: const Alignment(0, 0),
                        child: ListenableBuilder(
                          listenable: c,
                          builder: (_, _) => EventToast(event: c.lastEvent),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: ListenableBuilder(
                        listenable: c,
                        builder: (_, _) => ConfettiOverlay(trigger: c.celebrationId),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.controller, required this.onMenu});
  final GameController controller;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final settings = services.settings.settings;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          RoundIconButton(icon: Icons.pause_rounded, tooltip: 'Pause', onTap: onMenu),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(controller.state.mode.label, style: AppText.title(18)),
                _ElapsedClock(controller: controller),
              ],
            ),
          ),
          RoundIconButton(
            icon: settings.soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            tooltip: settings.soundEnabled ? 'Mute' : 'Unmute',
            onTap: () => services.settings.update(settings.copyWith(soundEnabled: !settings.soundEnabled)),
          ),
        ],
      ),
    );
  }
}

class _ElapsedClock extends StatefulWidget {
  const _ElapsedClock({required this.controller});
  final GameController controller;

  @override
  State<_ElapsedClock> createState() => _ElapsedClockState();
}

class _ElapsedClockState extends State<_ElapsedClock> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 1), (_) {
    if (mounted) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    formatDuration(widget.controller.elapsedMs),
    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, fontFeatures: [FontFeature.tabularFigures()]),
  );
}

class _PanelRow extends StatelessWidget {
  const _PanelRow({required this.controller, required this.width, required this.height, required this.top});
  final GameController controller;
  final double width;
  final double height;
  final bool top;

  @override
  Widget build(BuildContext context) {
    final left = top ? PlayerColor.red : PlayerColor.blue;
    final right = top ? PlayerColor.green : PlayerColor.yellow;
    return SizedBox(
      width: width,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Row(
          children: [
            Expanded(child: _seat(left, mirrored: false)),
            const SizedBox(width: 10),
            Expanded(child: _seat(right, mirrored: true)),
          ],
        ),
      ),
    );
  }

  Widget _seat(PlayerColor color, {required bool mirrored}) {
    final s = controller.state;
    final index = s.indexOf(color);
    if (index < 0) return EmptySeat(height: height);
    final player = s.players[index];
    final active = !s.isFinished && s.currentIndex == index;
    final canRoll = active && controller.canRoll;
    return GestureDetector(
      onTap: canRoll ? controller.rollDice : null,
      child: PlayerPanel(
        player: player,
        active: active,
        height: height,
        mirrored: mirrored,
        diceValue: controller.diceFace,
        rolling: active && controller.isRolling,
        onRoll: canRoll ? controller.rollDice : null,
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.controller});
  final GameController controller;

  String _text() {
    final c = controller;
    final s = c.state;
    if (s.isFinished) return '${s.playerOf(s.rankings.first).name} wins!';
    final p = s.currentPlayer;
    final you = p.name == 'You';
    if (c.isRolling) return you ? 'Rolling…' : '${p.name} is rolling…';
    if (c.canRoll) return you ? 'Your turn — tap the dice' : '${p.name}, tap the dice';
    if (c.awaitingHumanMove) {
      return 'Tap a glowing token to move ${s.diceValue}';
    }
    if (p.isComputer) return '${p.name} is playing…';
    return you ? 'Your move' : '${p.name}\'s move';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.state;
        final color = s.isFinished ? s.rankings.first : s.currentPlayer.color;
        final text = _text();
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(anim),
                  child: child,
                ),
              ),
              child: Container(
                key: ValueKey(text),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.base.withValues(alpha: 0.6)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: color.base, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PauseMenu extends StatelessWidget {
  const _PauseMenu();

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: GameCard(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              child: ListenableBuilder(
                listenable: services.settings,
                builder: (context, _) {
                  final s = services.settings.settings;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Paused', style: AppText.title(32)),
                      const SizedBox(height: 20),
                      GameButton(
                        label: 'Resume',
                        icon: Icons.play_arrow_rounded,
                        onTap: () => Navigator.pop(context, _MenuAction.resume),
                      ),
                      const SizedBox(height: 12),
                      GameButton(
                        label: 'Restart',
                        icon: Icons.restart_alt_rounded,
                        style: GameButtonStyle.secondary,
                        onTap: () => Navigator.pop(context, _MenuAction.restart),
                      ),
                      const SizedBox(height: 12),
                      GameButton(
                        label: 'How to Play',
                        icon: Icons.menu_book_rounded,
                        style: GameButtonStyle.ghost,
                        onTap: () => Navigator.pop(context, _MenuAction.rules),
                      ),
                      const SizedBox(height: 12),
                      GameButton(
                        label: 'Save & Exit',
                        icon: Icons.home_rounded,
                        style: GameButtonStyle.ghost,
                        onTap: () => Navigator.pop(context, _MenuAction.home),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          _ToggleChip(
                            icon: s.soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                            label: 'Sound',
                            value: s.soundEnabled,
                            onTap: () => services.settings.update(s.copyWith(soundEnabled: !s.soundEnabled)),
                          ),
                          _ToggleChip(
                            icon: s.vibrationEnabled ? Icons.vibration_rounded : Icons.mobile_off_rounded,
                            label: 'Vibration',
                            value: s.vibrationEnabled,
                            onTap: () => services.settings.update(s.copyWith(vibrationEnabled: !s.vibrationEnabled)),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({required this.icon, required this.label, required this.value, required this.onTap});
  final IconData icon;
  final String label;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: value ? AppColors.gold.withValues(alpha: 0.18) : AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: value ? AppColors.gold : AppColors.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: value ? AppColors.gold : AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: value ? AppColors.textPrimary : AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}
