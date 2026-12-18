import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../domain/models/game_state.dart';
import '../../domain/models/player.dart';
import '../../domain/models/player_color.dart';
import '../widgets/common.dart';
import '../widgets/ludo_colors.dart';
import 'game_screen.dart';
import 'how_to_play_screen.dart';
import 'popups.dart';
import 'stats_screen.dart';

/// Lets the hub refresh (saved game, stats) whenever it becomes visible again.
final RouteObserver<ModalRoute<void>> homeRouteObserver = RouteObserver<ModalRoute<void>>();

enum HomeTab { stats, play, rules }

/// The hub: purple top bar, three tabs and a raised Play tab in the middle.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static Route<void> route() => PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 500),
    pageBuilder: (_, _, _) => const HomeScreen(),
    transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
  );

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin, RouteAware {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..forward();
  HomeTab _tab = HomeTab.play;
  GameState? _saved;
  int _generation = 0;
  bool _subscribed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _saved = AppScope.of(context).games.load();
    final route = ModalRoute.of(context);
    if (!_subscribed && route != null) {
      _subscribed = true;
      homeRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() => _refresh();

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _saved = AppScope.of(context).games.load();
      _generation++;
    });
  }

  @override
  void dispose() {
    homeRouteObserver.unsubscribe(this);
    _intro.dispose();
    super.dispose();
  }

  Future<void> _discardSave() async {
    final ok = await confirmPopup(
      context,
      title: 'Discard?',
      message: 'Your unfinished game will be deleted.',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep',
      confirmColor: GlossColor.red,
    );
    if (!ok || !mounted) return;
    await AppScope.of(context).games.clear();
    _refresh();
  }

  void _quickMatch() {
    final s = AppScope.of(context).settings.settings;
    const me = PlayerColor.red;
    launchGame(context, [
      PlayerSetup(color: me, name: s.playerName),
      for (final c in opponentColors(me, 3))
        PlayerSetup(color: c, name: '${c.label} Bot', kind: PlayerKind.computer, difficulty: s.difficulty),
    ], GameMode.vsComputer);
  }

  Widget _reveal(double start, Widget child) {
    final anim = CurvedAnimation(
      parent: _intro,
      curve: Interval(start, (start + 0.5).clamp(0, 1), curve: Curves.easeOutBack),
    );
    return FadeTransition(
      opacity: CurvedAnimation(parent: _intro, curve: Interval(start, (start + 0.4).clamp(0, 1))),
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.2), end: Offset.zero).animate(anim),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return Scaffold(
      body: SkyBackground(
        child: Column(
          children: [
            ListenableBuilder(
              listenable: services.settings,
              builder: (context, _) =>
                  _TopBar(wins: services.stats.loadStats().vsComputerWins, generation: _generation),
            ),
            Expanded(
              child: IndexedStack(
                index: _tab.index,
                children: [
                  StatsView(key: ValueKey('stats$_generation'), bottomPadding: 16),
                  _playTab(),
                  ListenableBuilder(
                    listenable: services.settings,
                    builder: (_, _) => RulesView(rules: services.settings.settings.rules, bottomPadding: 16),
                  ),
                ],
              ),
            ),
            _TabBar(selected: _tab, onSelect: (t) => setState(() => _tab = t)),
          ],
        ),
      ),
    );
  }

  Widget _playTab() {
    final saved = _saved;
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 560;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  _reveal(0, _Logo(size: compact ? 0.8 : 1)),
                  SizedBox(height: compact ? 12 : 22),
                  if (saved != null) ...[
                    _reveal(
                      0.1,
                      _ContinueCard(
                        game: saved,
                        onContinue: () => Navigator.of(context).push(GameScreen.route(saved)),
                        onDiscard: _discardSave,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _reveal(
                    0.2,
                    _ModeCard(
                      title: 'vs Computer',
                      subtitle: 'Beat 1–3 clever bots',
                      icon: Icons.smart_toy_rounded,
                      color: GlossColor.orange,
                      onTap: () => showQuickPlay(context, GameMode.vsComputer),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _reveal(
                    0.3,
                    _ModeCard(
                      title: 'Pass & Play',
                      subtitle: '2–4 friends on one phone',
                      icon: Icons.groups_rounded,
                      color: GlossColor.blue,
                      onTap: () => showQuickPlay(context, GameMode.localMultiplayer),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _reveal(
                    0.4,
                    _Pulse(
                      child: GameButton(label: 'Quick Match', icon: Icons.bolt_rounded, height: 60, onTap: _quickMatch),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Purple top bar: profile avatar + name, wins counter and the options gear.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.wins, required this.generation});
  final int wins;
  final int generation;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).settings.settings;
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(12, top + 8, 12, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.purpleLight, AppColors.purple],
        ),
        border: const Border(bottom: BorderSide(color: AppColors.purpleEdge, width: 3)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Row(
        children: [
          Tooltip(
            message: 'Profile',
            child: Pressable(
              onTap: () => showProfile(context),
              child: PlayerAvatar.profile(iconIndex: s.avatarIcon, colorIndex: s.avatarColor, size: 48),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedText(s.playerName, size: 20, stroke: AppColors.purpleEdge, depth: 1.5),
                ),
                const SizedBox(height: 4),
                InfoPill(icon: Icons.emoji_events_rounded, text: '$wins wins'),
              ],
            ),
          ),
          RoundIconButton(
            icon: Icons.settings_rounded,
            tooltip: 'Options',
            color: GlossColor.blue,
            onTap: () => showGameOptions(context),
          ),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({this.size = 1});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LudoMark(size: 58 * size),
            SizedBox(width: 12 * size),
            OutlinedText(
              'LUDO',
              size: 62 * size,
              gradient: const [Color(0xFFFFF07A), Color(0xFFFFB020), Color(0xFFFF7A1A)],
              stroke: AppColors.outline,
              strokeWidth: 9 * size,
              depth: 5 * size,
            ),
          ],
        ),
        OutlinedText(
          'OFFLINE',
          size: 26 * size,
          gradient: const [Color(0xFFBFE6FF), Color(0xFF4FA3FF), Color(0xFF3550E0)],
          stroke: AppColors.outline,
          strokeWidth: 6 * size,
          depth: 3 * size,
        ),
      ],
    );
  }
}

/// Big glossy card that opens the quick-start popup for a mode.
class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final GlossColor color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Semantics(
        label: title,
        child: Container(
          height: 96,
          padding: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            color: color.edge,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 10, offset: const Offset(0, 5)),
            ],
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [color.light, color.base],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: 90,
                  right: 18,
                  top: 6,
                  height: 18,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [BoxShadow(color: color.edge, offset: const Offset(0, 3))],
                        ),
                        child: Icon(icon, size: 36, color: color.base),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            OutlinedText(title, size: 26, stroke: color.edge, depth: 2),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(13, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 34),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.game, required this.onContinue, required this.onDiscard});
  final GameState game;
  final VoidCallback onContinue;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    return GameCard(
      borderColor: AppColors.gold,
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Continue game', style: AppText.title(19)),
                const SizedBox(height: 5),
                Row(
                  children: [
                    for (final p in game.players)
                      Container(
                        width: 15,
                        height: 15,
                        margin: const EdgeInsets.only(right: 5),
                        decoration: BoxDecoration(
                          color: p.color.base,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        '${game.mode.label} · ${formatDuration(game.elapsedMs)}',
                        style: AppText.body(12, color: AppColors.inkSoft),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          GameButton(label: 'Resume', height: 44, expand: false, onTap: onContinue),
          IconButton(
            tooltip: 'Discard saved game',
            onPressed: onDiscard,
            icon: const Icon(Icons.close_rounded, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }
}

/// Gentle "breathing" scale to draw the eye to the main call to action.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});
  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(begin: 1.0, end: 1.04).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
    child: widget.child,
  );
}

/// Bottom tab bar with the Play tab raised in the centre.
class _TabBar extends StatelessWidget {
  const _TabBar({required this.selected, required this.onSelect});
  final HomeTab selected;
  final ValueChanged<HomeTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.only(bottom: bottom),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.purple, AppColors.purpleDark],
        ),
        border: const Border(top: BorderSide(color: Colors.white, width: 3)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 8, offset: const Offset(0, -2))],
      ),
      child: SizedBox(
        height: 70,
        child: Row(
          children: [
            Expanded(child: _tab(HomeTab.stats, Icons.leaderboard_rounded, 'Stats')),
            Expanded(child: _tab(HomeTab.play, Icons.casino_rounded, 'Play')),
            Expanded(child: _tab(HomeTab.rules, Icons.menu_book_rounded, 'Rules')),
          ],
        ),
      ),
    );
  }

  Widget _tab(HomeTab tab, IconData icon, String label) {
    final active = tab == selected;
    final c = tab == HomeTab.play ? GlossColor.orange : GlossColor.blue;
    return Pressable(
      onTap: () => onSelect(tab),
      child: Semantics(
        label: label,
        selected: active,
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          margin: EdgeInsets.fromLTRB(6, active ? 4 : 8, 6, active ? 6 : 8),
          decoration: active
              ? BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [c.light, c.base],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: [BoxShadow(color: c.edge, offset: const Offset(0, 3))],
                )
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: active ? 1.15 : 1,
                duration: const Duration(milliseconds: 220),
                child: Icon(
                  icon,
                  color: active ? Colors.white : Colors.white.withValues(alpha: 0.75),
                  size: 26,
                  shadows: active ? [Shadow(color: c.edge, offset: const Offset(0, 2))] : null,
                ),
              ),
              const SizedBox(height: 2),
              active
                  ? OutlinedText(label.toUpperCase(), size: 13, stroke: c.edge, depth: 0)
                  : Text(label, style: AppText.title(12, color: Colors.white.withValues(alpha: 0.75))),
            ],
          ),
        ),
      ),
    );
  }
}
