import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../domain/models/game_state.dart';
import '../widgets/common.dart';
import '../widgets/ludo_colors.dart';
import 'game_screen.dart';
import 'how_to_play_screen.dart';
import 'settings_screen.dart';
import 'setup_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..forward();
  GameState? _saved;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _saved = AppScope.of(context).games.load();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Future<void> _go(Route<void> route) async {
    await Navigator.of(context).push(route);
    if (mounted) setState(() => _saved = AppScope.of(context).games.load());
  }

  Future<void> _discardSave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Discard saved game?', style: AppText.title(22)),
        content: const Text('Your unfinished game will be deleted.', style: TextStyle(color: AppColors.textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Discard')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await AppScope.of(context).games.clear();
    if (mounted) setState(() => _saved = null);
  }

  Widget _reveal(double start, Widget child) {
    final anim = CurvedAnimation(
      parent: _intro,
      curve: Interval(start, (start + 0.5).clamp(0, 1), curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.15), end: Offset.zero).animate(anim),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final compact = box.maxHeight < 640;
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      children: [
                        _reveal(
                          0,
                          Column(
                            children: [
                              LudoMark(size: compact ? 76 : 104),
                              SizedBox(height: compact ? 10 : 18),
                              Text(
                                'LUDO',
                                style: AppText.title(compact ? 52 : 64).copyWith(
                                  shadows: const [Shadow(color: Colors.black54, offset: Offset(0, 4), blurRadius: 8)],
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Classic board game · fully offline',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 15),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: compact ? 20 : 36),
                        if (saved != null) ...[
                          _reveal(
                            0.15,
                            _ContinueCard(
                              game: saved,
                              onContinue: () => _go(GameScreen.route(saved)),
                              onDiscard: _discardSave,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        _reveal(
                          0.25,
                          GameButton(
                            label: 'Play vs Computer',
                            icon: Icons.smart_toy_rounded,
                            onTap: () => _go(SetupScreen.route(GameMode.vsComputer)),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _reveal(
                          0.35,
                          GameButton(
                            label: 'Pass & Play',
                            icon: Icons.groups_rounded,
                            style: GameButtonStyle.secondary,
                            onTap: () => _go(SetupScreen.route(GameMode.localMultiplayer)),
                          ),
                        ),
                        SizedBox(height: compact ? 18 : 28),
                        _reveal(
                          0.45,
                          Row(
                            children: [
                              Expanded(
                                child: _Tile(
                                  icon: Icons.leaderboard_rounded,
                                  label: 'Stats',
                                  onTap: () => _go(StatsScreen.route()),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _Tile(
                                  icon: Icons.menu_book_rounded,
                                  label: 'How to Play',
                                  onTap: () =>
                                      _go(HowToPlayScreen.route(rules: AppScope.of(context).settings.settings.rules)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _Tile(
                                  icon: Icons.settings_rounded,
                                  label: 'Settings',
                                  onTap: () => _go(SettingsScreen.route()),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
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
      borderColor: AppColors.gold.withValues(alpha: 0.7),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Continue game', style: AppText.title(20)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final p in game.players)
                      Container(
                        width: 16,
                        height: 16,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: p.color.base,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${game.mode.label} · ${formatDuration(game.elapsedMs)}',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          GameButton(label: 'Resume', height: 46, expand: false, onTap: onContinue),
          IconButton(
            tooltip: 'Discard saved game',
            onPressed: onDiscard,
            icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: GameCard(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
        child: Column(
          children: [
            Icon(icon, color: AppColors.gold, size: 28),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
