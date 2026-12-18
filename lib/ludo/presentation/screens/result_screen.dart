import 'package:flutter/material.dart';

import '../../../app_scope.dart';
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

  /// Stars for a finishing place: 1st = 3 … 4th = 0.
  static int starsForRank(int rank) => (4 - rank).clamp(0, 3);

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..forward();

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Animation<double> _stagger(double start, double end, [Curve curve = Curves.easeOutBack]) => CurvedAnimation(
    parent: _intro,
    curve: Interval(start, end, curve: curve),
  );

  @override
  Widget build(BuildContext context) {
    final s = widget.result;
    final standings = s.standings;
    final winner = standings.first;
    final vsCpu = s.mode == GameMode.vsComputer;
    final human = vsCpu ? standings.where((p) => !p.isComputer).firstOrNull : null;
    final humanWon = !winner.isComputer;
    final headline = vsCpu ? (humanWon ? 'Victory!' : 'Good Game!') : '${winner.name} wins!';
    final stars = human == null ? 3 : ResultScreen.starsForRank(human.finishRank ?? standings.indexOf(human) + 1);
    final settings = AppScope.of(context).settings.settings;

    return Scaffold(
      body: SkyBackground(
        animated: true,
        child: Stack(
          children: [
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      children: [
                        StarTrio(filled: stars, size: 62, animation: _intro),
                        const SizedBox(height: 4),
                        Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.topCenter,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 34),
                              child: _ResultCard(
                                headline: headline,
                                subtitle: vsCpu && !humanWon
                                    ? '${winner.name} took first place'
                                    : '${winner.name} brought all four tokens home',
                                children: [
                                  for (var i = 0; i < standings.length; i++)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: SlideTransition(
                                        position: Tween(
                                          begin: const Offset(0.3, 0),
                                          end: Offset.zero,
                                        ).animate(_stagger(0.35 + i * 0.08, 0.7 + i * 0.07)),
                                        child: FadeTransition(
                                          opacity: _stagger(0.35 + i * 0.08, 0.7 + i * 0.07, Curves.easeOut),
                                          child: _StandingRow(
                                            player: standings[i],
                                            avatar: vsCpu && !standings[i].isComputer
                                                ? PlayerAvatar.profile(
                                                    iconIndex: settings.avatarIcon,
                                                    colorIndex: settings.avatarColor,
                                                    size: 40,
                                                  )
                                                : PlayerAvatar.seat(
                                                    seat: standings[i].color,
                                                    computer: standings[i].isComputer,
                                                    size: 40,
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                                    decoration: BoxDecoration(
                                      color: AppColors.cardInner,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: Colors.white, width: 2),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                      children: [
                                        _Fact(
                                          icon: Icons.timer_rounded,
                                          label: 'Duration',
                                          value: formatDuration(s.elapsedMs),
                                        ),
                                        _Fact(icon: Icons.casino_rounded, label: 'Rolls', value: '${s.turnCount}'),
                                        _Fact(
                                          icon: Icons.bolt_rounded,
                                          label: 'Captures',
                                          value: '${s.players.fold<int>(0, (t, p) => t + p.captures)}',
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: GameButton(
                                          label: 'Home',
                                          icon: Icons.home_rounded,
                                          color: GlossColor.blue,
                                          height: 52,
                                          onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: GameButton(
                                          label: 'Play Again',
                                          icon: Icons.replay_rounded,
                                          height: 52,
                                          onTap: () =>
                                              Navigator.of(context)
                                                  .pushReplacement(GameScreen.route(GameFactory.rematch(s))),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            ScaleTransition(
                              scale: _stagger(0.05, 0.5),
                              child: _Trophy(color: winner.color.base),
                            ),
                          ],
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

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.headline, required this.subtitle, required this.children});
  final String headline;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 52, 16, 14),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.purpleLight, AppColors.purple],
                ),
              ),
              child: Column(
                children: [
                  OutlinedText(
                    headline,
                    size: 36,
                    gradient: const [Color(0xFFFFF3A0), AppColors.gold, Color(0xFFFF9A1F)],
                    stroke: AppColors.purpleEdge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: AppText.body(14, color: Colors.white.withValues(alpha: 0.9)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
              child: Column(children: children),
            ),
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
      width: 78,
      height: 78,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Color(0xFFFFF3A0), AppColors.gold, AppColors.goldDark],
        ),
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 18, spreadRadius: 2),
          BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 6, offset: const Offset(0, 4)),
        ],
      ),
      child: const Icon(
        Icons.emoji_events_rounded,
        size: 44,
        color: Colors.white,
        shadows: [Shadow(color: AppColors.goldDark, offset: Offset(0, 2))],
      ),
    );
  }
}

class _StandingRow extends StatelessWidget {
  const _StandingRow({required this.player, required this.avatar});
  final LudoPlayer player;
  final Widget avatar;

  @override
  Widget build(BuildContext context) {
    final rank = player.finishRank;
    final first = rank == 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      decoration: BoxDecoration(
        color: first ? const Color(0xFFFFF6D6) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: first ? AppColors.gold : player.color.light, width: 2.5),
      ),
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(player.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title(18)),
                Text(
                  '${player.tokensHome}/$kTokensPerPlayer home · ${player.captures} captures',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(12, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: first ? [AppColors.gold, AppColors.goldDark] : [player.color.light, player.color.base],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Text(rank == null ? '–' : ordinal(rank), style: AppText.title(16, color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Icon(icon, color: AppColors.purple, size: 22),
      const SizedBox(height: 4),
      Text(value, style: AppText.title(18)),
      Text(label, style: AppText.body(12, color: AppColors.inkSoft)),
    ],
  );
}
