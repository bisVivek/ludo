import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../data/stats_repository.dart';
import '../../domain/models/game_state.dart';
import '../widgets/common.dart';
import '../widgets/ludo_colors.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const StatsScreen());

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SkyBackground(
      child: SafeArea(
        child: Column(
          children: [
            ScreenHeader(title: 'Statistics'),
            Expanded(child: StatsView()),
          ],
        ),
      ),
    ),
  );
}

/// Statistics and match history; used by [StatsScreen] and the home hub.
/// Reads the repository on every build so it is current after each game.
class StatsView extends StatefulWidget {
  const StatsView({super.key, this.bottomPadding = 24});
  final double bottomPadding;

  @override
  State<StatsView> createState() => _StatsViewState();
}

class _StatsViewState extends State<StatsView> {
  Future<void> _clear() async {
    final ok = await confirmPopup(
      context,
      title: 'Reset Stats?',
      message: 'All statistics and match history will be deleted.',
      confirmLabel: 'Reset',
      confirmColor: GlossColor.red,
    );
    if (!ok || !mounted) return;
    await AppScope.of(context).stats.clear();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).stats;
    final s = repo.loadStats();
    final history = repo.loadHistory();
    final players = s.players.values.toList()..sort((a, b) => b.wins.compareTo(a.wins));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: s.gamesPlayed == 0
            ? const _Empty()
            : ListView(
                padding: EdgeInsets.fromLTRB(16, 4, 16, widget.bottomPadding),
                children: [
                  const SectionLabel('vs Computer'),
                  _TileGrid(
                    children: [
                      _StatTile(value: '${s.vsComputerWins}', label: 'Wins', tint: GlossColor.green),
                      _StatTile(value: '${s.vsComputerLosses}', label: 'Losses', tint: GlossColor.red),
                      _StatTile(value: '${(s.winRate * 100).round()}%', label: 'Win rate', tint: GlossColor.blue),
                      _StatTile(value: '${s.currentStreak}', label: 'Streak', tint: GlossColor.orange),
                      _StatTile(value: '${s.bestStreak}', label: 'Best streak', tint: GlossColor.gold),
                      _StatTile(
                        value: s.fastestWinMs == null ? '–' : formatDuration(s.fastestWinMs!),
                        label: 'Fastest win',
                        tint: GlossColor.purple,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const SectionLabel('All games'),
                  _TileGrid(
                    children: [
                      _StatTile(value: '${s.gamesPlayed}', label: 'Played', tint: GlossColor.blue),
                      _StatTile(value: '${s.localGames}', label: 'Pass & Play', tint: GlossColor.purple),
                      _StatTile(value: formatDuration(s.totalPlayMs), label: 'Time played', tint: GlossColor.green),
                      _StatTile(value: '${s.humanCaptures}', label: 'Captures', tint: GlossColor.red),
                      _StatTile(value: '${s.humanTokensHome}', label: 'Tokens home', tint: GlossColor.gold),
                      _StatTile(value: '${players.length}', label: 'Players', tint: GlossColor.orange),
                    ],
                  ),
                  if (players.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const SectionLabel('Players'),
                    GameCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          for (var i = 0; i < players.length; i++)
                            ListTile(
                              leading: _RankBubble(rank: i + 1),
                              title: Text(players[i].name, style: AppText.body(15)),
                              subtitle: Text(
                                '${players[i].played} played · ${players[i].captures} captures',
                                style: AppText.body(12, color: AppColors.inkSoft, weight: FontWeight.w600),
                              ),
                              trailing: Text('${players[i].wins} W  ${players[i].losses} L', style: AppText.title(16)),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const SectionLabel('Recent matches'),
                  for (final m in history)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MatchRow(match: m),
                    ),
                  const SizedBox(height: 8),
                  GameButton(
                    label: 'Reset Stats',
                    icon: Icons.delete_outline_rounded,
                    color: GlossColor.red,
                    height: 48,
                    onTap: _clear,
                  ),
                ],
              ),
      ),
    );
  }
}

class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 3,
    shrinkWrap: true,
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 10,
    crossAxisSpacing: 10,
    childAspectRatio: 1.05,
    children: children,
  );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: GameCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const StarTrio(filled: 0, size: 44),
            const SizedBox(height: 10),
            Text('No games yet', style: AppText.title(24)),
            const SizedBox(height: 6),
            Text(
              'Finish a game and your wins, streaks and match history will show up here.',
              textAlign: TextAlign.center,
              style: AppText.body(14, color: AppColors.inkSoft, weight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RankBubble extends StatelessWidget {
  const _RankBubble({required this.rank});
  final int rank;

  @override
  Widget build(BuildContext context) {
    final c = rank == 1 ? GlossColor.gold : GlossColor.purple;
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.light, c.base]),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Text('$rank', style: AppText.title(17, color: Colors.white)),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label, required this.tint});
  final String value;
  final String label;
  final GlossColor tint;

  @override
  Widget build(BuildContext context) => GameCard(
    padding: const EdgeInsets.all(6),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          child: OutlinedText(value, size: 28, gradient: [tint.light, tint.base], stroke: tint.edge, depth: 1.5),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.body(12, color: AppColors.inkSoft),
        ),
      ],
    ),
  );
}

class _MatchRow extends StatelessWidget {
  const _MatchRow({required this.match});
  final MatchRecord match;

  @override
  Widget build(BuildContext context) {
    final d = match.endedAt;
    String two(int n) => n.toString().padLeft(2, '0');
    final date = '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
    final won = match.mode == GameMode.vsComputer ? (match.humanWonVsComputer ? 'Won' : 'Lost') : null;
    return GameCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(match.mode.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title(17)),
              ),
              if (won != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: won == 'Won' ? AppColors.success : AppColors.danger,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(won, style: AppText.body(12, color: Colors.white)),
                ),
              ],
              const Spacer(),
              Text(formatDuration(match.durationMs), style: AppText.body(12, color: AppColors.inkSoft)),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            date,
            style: AppText.body(12, color: AppColors.inkSoft, weight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final p in match.participants)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${ordinal(p.rank)} ', style: AppText.body(12, color: AppColors.inkSoft)),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: p.color.base, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text(p.name, style: AppText.body(13)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
