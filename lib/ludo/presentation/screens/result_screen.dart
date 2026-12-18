import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../application/game_factory.dart';
import '../../domain/models/game_state.dart';
import '../../domain/models/player.dart';
import '../widgets/common.dart';
import '../widgets/confetti.dart';
import '../widgets/ludo_colors.dart';
import 'game_screen.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.result});

  final GameState result;

  static Route<void> route(GameState result) => PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 450),
    pageBuilder: (_, _, _) => ResultScreen(result: result),
    transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
  );

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
    ..forward();

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Animation<double> _stagger(double start, double end) => CurvedAnimation(
    parent: _intro,
    curve: Interval(start, end, curve: Curves.easeOutBack),
  );

  @override
  Widget build(BuildContext context) {
    final s = widget.result;
    final standings = s.standings;
    final winner = standings.first;
    final humanWon = !winner.isComputer;
    final headline = s.mode == GameMode.vsComputer ? (humanWon ? 'Victory!' : 'Good game!') : '${winner.name} wins!';

    return Scaffold(
      body: GameBackground(
        child: Stack(
          children: [
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      children: [
                        ScaleTransition(
                          scale: _stagger(0, 0.45),
                          child: _Trophy(color: winner.color.base),
                        ),
                        const SizedBox(height: 12),
                        FadeTransition(
                          opacity: _stagger(0.2, 0.55),
                          child: Column(
                            children: [
                              Text(
                                headline,
                                style: AppText.title(40, color: AppColors.gold),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.mode == GameMode.vsComputer && !humanWon
                                    ? '${winner.name} took first place'
                                    : '${winner.name} brought all four tokens home',
                                style: const TextStyle(color: AppColors.textSecondary, fontSize: 15),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        for (var i = 0; i < standings.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: SlideTransition(
                              position: Tween(
                                begin: const Offset(0.3, 0),
                                end: Offset.zero,
                              ).animate(_stagger(0.3 + i * 0.1, 0.7 + i * 0.08)),
                              child: FadeTransition(
                                opacity: _stagger(0.3 + i * 0.1, 0.7 + i * 0.08),
                                child: _StandingRow(player: standings[i]),
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        GameCard(
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _Fact(icon: Icons.timer_rounded, label: 'Duration', value: formatDuration(s.elapsedMs)),
                              _Fact(icon: Icons.casino_rounded, label: 'Rolls', value: '${s.turnCount}'),
                              _Fact(
                                icon: Icons.bolt_rounded,
                                label: 'Captures',
                                value: '${s.players.fold<int>(0, (t, p) => t + p.captures)}',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        GameButton(
                          label: 'Play Again',
                          icon: Icons.replay_rounded,
                          onTap: () => Navigator.of(context).pushReplacement(GameScreen.route(GameFactory.rematch(s))),
                        ),
                        const SizedBox(height: 12),
                        GameButton(
                          label: 'Home',
                          icon: Icons.home_rounded,
                          style: GameButtonStyle.ghost,
                          onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Positioned.fill(child: ConfettiOverlay(trigger: 1, duration: Duration(milliseconds: 3200))),
          ],
        ),
      ),
    );
  }
}

class _Trophy extends StatelessWidget {
  const _Trophy({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 132,
      height: 132,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)]),
      ),
      child: Center(
        child: Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFFFFE08A), AppColors.gold, AppColors.goldDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: 0.5), blurRadius: 30)],
          ),
          child: const Icon(Icons.emoji_events_rounded, size: 56, color: Color(0xFF5A3A00)),
        ),
      ),
    );
  }
}

class _StandingRow extends StatelessWidget {
  const _StandingRow({required this.player});
  final LudoPlayer player;

  @override
  Widget build(BuildContext context) {
    final rank = player.finishRank ?? 4;
    final medal = switch (rank) {
      1 => AppColors.gold,
      2 => const Color(0xFFD5DCE8),
      3 => const Color(0xFFE09A5B),
      _ => AppColors.surfaceHigh,
    };
    return GameCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: rank == 1 ? AppColors.gold : null,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: medal, shape: BoxShape.circle),
            child: Text(ordinal(rank), style: AppText.title(14, color: const Color(0xFF2B1A00))),
          ),
          const SizedBox(width: 12),
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: player.color.base, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(player.name, style: AppText.title(19), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                  player.isComputer ? 'Computer · ${player.difficulty.label}' : 'Player',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
          _MiniStat(icon: Icons.home_rounded, value: '${player.tokensHome}/4'),
          const SizedBox(width: 12),
          _MiniStat(icon: Icons.bolt_rounded, value: '${player.captures}'),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.value});
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 16, color: AppColors.textSecondary),
      const SizedBox(width: 3),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
    ],
  );
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Icon(icon, color: AppColors.gold, size: 22),
      const SizedBox(height: 4),
      Text(value, style: AppText.title(20)),
      Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
    ],
  );
}
