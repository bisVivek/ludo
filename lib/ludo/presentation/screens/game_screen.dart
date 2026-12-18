import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../application/game_controller.dart';
import '../../application/game_factory.dart';
import '../../domain/board/board_layout.dart';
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
    transitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (_, _, _) => GameScreen(initial: state),
    transitionsBuilder: (_, anim, _, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(
        scale: Tween(begin: 1.06, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  );

  /// The device owner's seat: the only human seat in a game against the
  /// computer. Pass & Play has no single owner, so it returns null there.
  static int? ownerIndex(GameState s) {
    if (s.mode != GameMode.vsComputer) return null;
    final humans = [
      for (var i = 0; i < s.players.length; i++)
        if (!s.players[i].isComputer) i,
    ];
    return humans.length == 1 ? humans.single : null;
  }

  /// The colour drawn in the bottom-right corner: the owner's colour, else
  /// the first human seat (seat 1 in Pass & Play), else the first seat.
  static PlayerColor viewerColor(GameState s) {
    final owner = ownerIndex(s);
    if (owner != null) return s.players[owner].color;
    for (final p in s.players) {
      if (!p.isComputer) return p.color;
    }
    return s.players.first.color;
  }

  /// Shows the current profile name on the owner's seat, so a rename in the
  /// profile carries into saved games too.
  static GameState withProfileName(GameState s, String name) {
    final i = ownerIndex(s);
    final trimmed = name.trim();
    if (i == null || trimmed.isEmpty || s.players[i].name == trimmed) return s;
    return s.replacePlayer(s.players[i].copyWith(name: trimmed));
  }

  @override
  State<GameScreen> createState() => _GameScreenState();
}

enum _MenuAction { resume, restart, rules, home }

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  GameController? _controller;
  bool _leaving = false;

  /// 0 = flat top-down board, 1 = tilted 3D board.
  late final AnimationController _tilt = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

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
    _tilt.value = settings.board3d ? 1 : 0;
    _controller = GameController(
      initial: GameScreen.withProfileName(widget.initial, settings.playerName),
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
    _controller?.setBackgrounded(state != AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tilt.dispose();
    _controller?.dispose();
    super.dispose();
  }

  void _toggle3d() {
    final settings = AppScope.of(context).settings;
    final next = !settings.settings.board3d;
    settings.update(settings.settings.copyWith(board3d: next));
    next ? _tilt.animateTo(1, curve: Curves.easeOutBack) : _tilt.animateBack(0, curve: Curves.easeInOutCubic);
  }

  void _showResults(GameState finished) {
    if (!mounted || _leaving) return;
    _leaving = true;
    Navigator.of(context).pushReplacement(ResultScreen.route(finished));
  }

  Future<void> _openMenu() async {
    if (_leaving || c.state.isFinished) return;
    c.pause();
    final action = await showGamePopup<_MenuAction>(context, builder: (_) => _PauseMenu(onToggle3d: _toggle3d));
    if (!mounted) return;
    switch (action) {
      case null:
      case _MenuAction.resume:
        c.resume();
      case _MenuAction.rules:
        await Navigator.of(context).push(HowToPlayScreen.route(rules: c.state.rules));
        if (mounted) c.resume();
      case _MenuAction.restart:
        final ok = await confirmPopup(
          context,
          title: 'Restart?',
          message: 'The current game will be lost.',
          confirmLabel: 'Restart',
        );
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

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _openMenu();
      },
      child: Scaffold(
        body: SkyBackground(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                const topBar = 60.0, status = 48.0, gap = 10.0;
                final w = box.maxWidth, h = box.maxHeight;
                final panel = (w * 0.19).clamp(64.0, 100.0);
                final available = h - topBar - status - panel * 2 - gap * 5;
                final board = max(200.0, min(w - 20, available)).toDouble();
                final rowWidth = max(board, min(w - 20, 520.0)).toDouble();
                final turns = BoardLayout.viewTurnsFor(GameScreen.viewerColor(c.state));
                return Stack(
                  children: [
                    Column(
                      children: [
                        SizedBox(
                          height: topBar,
                          child: ListenableBuilder(
                            listenable: services.settings,
                            builder: (_, _) => _TopBar(controller: c, onMenu: _openMenu, onToggle3d: _toggle3d),
                          ),
                        ),
                        const Spacer(),
                        _PanelRow(controller: c, width: rowWidth, height: panel, top: true, quarterTurns: turns),
                        const SizedBox(height: gap),
                        AnimatedBuilder(
                          animation: _tilt,
                          builder: (_, _) =>
                              LudoBoardView(controller: c, size: board, tilt: _tilt.value, quarterTurns: turns),
                        ),
                        const SizedBox(height: gap),
                        _PanelRow(controller: c, width: rowWidth, height: panel, top: false, quarterTurns: turns),
                        const Spacer(),
                        SizedBox(
                          height: status,
                          child: _StatusBar(controller: c),
                        ),
                      ],
                    ),
                    Positioned.fill(
                      child: Align(
                        alignment: const Alignment(0, -0.1),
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
  const _TopBar({required this.controller, required this.onMenu, required this.onToggle3d});
  final GameController controller;
  final VoidCallback onMenu;
  final VoidCallback onToggle3d;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final settings = services.settings.settings;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          RoundIconButton(icon: Icons.pause_rounded, tooltip: 'Pause', onTap: onMenu),
          const SizedBox(width: 8),
          Expanded(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.purpleLight, AppColors.purple],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 6, offset: const Offset(0, 3)),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedText(controller.state.mode.label, size: 17, stroke: AppColors.purpleEdge, depth: 1),
                    _ElapsedClock(controller: controller),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _ViewToggle(is3d: settings.board3d, onTap: onToggle3d),
          const SizedBox(width: 8),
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

/// Orange "3D" / blue "2D" button that flips the board view.
class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.is3d, required this.onTap});
  final bool is3d;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = is3d ? GlossColor.orange : GlossColor.blue;
    return Tooltip(
      message: is3d ? 'Switch to 2D view' : 'Switch to 3D view',
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 54,
          height: 46,
          padding: const EdgeInsets.only(bottom: 3),
          decoration: BoxDecoration(
            color: color.edge,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 6, offset: const Offset(0, 3)),
            ],
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [color.light, color.base],
              ),
            ),
            child: Center(child: OutlinedText(is3d ? '3D' : '2D', size: 19, stroke: color.edge, depth: 1)),
          ),
        ),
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
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.timer_outlined, size: 12, color: Colors.white),
      const SizedBox(width: 3),
      Text(
        formatDuration(widget.controller.elapsedMs),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}

class _PanelRow extends StatelessWidget {
  const _PanelRow({
    required this.controller,
    required this.width,
    required this.height,
    required this.top,
    required this.quarterTurns,
  });
  final GameController controller;
  final double width;
  final double height;
  final bool top;
  final int quarterTurns;

  /// The colour whose yard is drawn in screen corner [corner] (clockwise from
  /// top-left: 0 TL, 1 TR, 2 BR, 3 BL) once the board is turned.
  PlayerColor _colorAt(int corner) => PlayerColor.values[(corner - quarterTurns) % 4];

  @override
  Widget build(BuildContext context) {
    final left = _colorAt(top ? 0 : 3);
    final right = _colorAt(top ? 1 : 2);
    final settings = AppScope.of(context).settings.settings;
    return SizedBox(
      width: width,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Row(
          children: [
            Expanded(child: _seat(left, settings.avatarIcon, settings.avatarColor, mirrored: false)),
            const SizedBox(width: 10),
            Expanded(child: _seat(right, settings.avatarIcon, settings.avatarColor, mirrored: true)),
          ],
        ),
      ),
    );
  }

  Widget _seat(PlayerColor color, int avatarIcon, int avatarColor, {required bool mirrored}) {
    final s = controller.state;
    final index = s.indexOf(color);
    if (index < 0) return EmptySeat(height: height);
    final player = s.players[index];
    final active = !s.isFinished && s.currentIndex == index;
    final canRoll = active && controller.canRoll;
    // Against the computer the owner's seat wears the profile avatar.
    final useProfile = GameScreen.ownerIndex(s) == index;
    return GestureDetector(
      onTap: canRoll ? controller.rollDice : null,
      child: PlayerPanel(
        player: player,
        active: active,
        height: height,
        mirrored: mirrored,
        diceValue: controller.diceFace,
        rolling: active && controller.isRolling,
        avatar: useProfile
            ? PlayerAvatar.profile(iconIndex: avatarIcon, colorIndex: avatarColor, size: height * 0.66)
            : null,
        isYou: useProfile,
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
    final you = p.name == 'You' || GameScreen.ownerIndex(s) == s.currentIndex;
    if (c.isRolling) return you ? 'Rolling…' : '${p.name} is rolling…';
    if (c.canRoll) return you ? 'Your turn — tap the dice' : '${p.name}, tap the dice';
    if (c.awaitingHumanMove) return 'Tap a glowing token to move ${s.diceValue}';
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
                padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.base, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.skyPattern.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: const Alignment(-0.3, -0.4),
                          colors: [color.light, color.base, color.dark],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(15)),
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
  const _PauseMenu({required this.onToggle3d});
  final VoidCallback onToggle3d;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return ListenableBuilder(
      listenable: services.settings,
      builder: (context, _) {
        final s = services.settings.settings;
        return GamePopup(
          title: 'Game Paused',
          onClose: () => Navigator.pop(context, _MenuAction.resume),
          child: Column(
            children: [
              GameButton(
                label: 'Resume',
                icon: Icons.play_arrow_rounded,
                height: 52,
                onTap: () => Navigator.pop(context, _MenuAction.resume),
              ),
              const SizedBox(height: 10),
              GameButton(
                label: 'Restart',
                icon: Icons.restart_alt_rounded,
                color: GlossColor.orange,
                height: 52,
                onTap: () => Navigator.pop(context, _MenuAction.restart),
              ),
              const SizedBox(height: 10),
              GameButton(
                label: 'How to Play',
                icon: Icons.menu_book_rounded,
                color: GlossColor.blue,
                height: 52,
                onTap: () => Navigator.pop(context, _MenuAction.rules),
              ),
              const SizedBox(height: 10),
              GameButton(
                label: 'Save & Exit',
                icon: Icons.home_rounded,
                color: GlossColor.red,
                height: 52,
                onTap: () => Navigator.pop(context, _MenuAction.home),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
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
                  _ToggleChip(icon: Icons.view_in_ar_rounded, label: '3D Board', value: s.board3d, onTap: onToggle3d),
                ],
              ),
            ],
          ),
        );
      },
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
      child: Semantics(
        toggled: value,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: value ? AppColors.success : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: value ? GlossColor.green.edge : AppColors.starEmpty, width: 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: value ? Colors.white : AppColors.inkSoft),
              const SizedBox(width: 6),
              Text(label, style: AppText.body(14, color: value ? Colors.white : AppColors.inkSoft)),
            ],
          ),
        ),
      ),
    );
  }
}
