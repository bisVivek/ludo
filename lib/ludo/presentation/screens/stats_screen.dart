import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../data/stats_repository.dart';
import '../../domain/models/game_state.dart';
import '../widgets/common.dart';
import '../widgets/ludo_colors.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const StatsScreen());

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  GameStats? _stats;
  List<MatchRecord> _history = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reload();
  }

  void _reload() {
    final repo = AppScope.of(context).stats;
    _stats = repo.loadStats();
    _history = repo.loadHistory();
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Reset statistics?', style: AppText.title(22)),
        content: const Text(
          'All statistics and match history will be deleted.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reset')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await AppScope.of(context).stats.clear();
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats ?? const GameStats();
    final players = s.players.values.toList()..sort((a, b) => b.wins.compareTo(a.wins));
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Column(
            children: [
              ScreenHeader(
                title: 'Statistics',
                trailing: s.gamesPlayed == 0
                    ? null
                    : RoundIconButton(icon: Icons.delete_outline_rounded, tooltip: 'Reset statistics', onTap: _clear),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: s.gamesPlayed == 0
                        ? const _Empty()
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            children: [
                              const SectionLabel('vs Computer'),
                              GridView.count(
                                crossAxisCount: 3,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 1.05,
                                children: [
                                  _StatTile(value: '${s.vsComputerWins}', label: 'Wins'),
                                  _StatTile(value: '${s.vsComputerLosses}', label: 'Losses'),
                                  _StatTile(value: '${(s.winRate * 100).round()}%', label: 'Win rate'),
                                  _StatTile(value: '${s.currentStreak}', label: 'Streak'),
                                  _StatTile(value: '${s.bestStreak}', label: 'Best streak'),
                                  _StatTile(
                                    value: s.fastestWinMs == null ? '–' : formatDuration(s.fastestWinMs!),
                                    label: 'Fastest win',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              const SectionLabel('All games'),
                              GridView.count(
                                crossAxisCount: 3,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 1.05,
                                children: [
                                  _StatTile(value: '${s.gamesPlayed}', label: 'Played'),
                                  _StatTile(value: '${s.localGames}', label: 'Pass & Play'),
                                  _StatTile(value: formatDuration(s.totalPlayMs), label: 'Time played'),
                                  _StatTile(value: '${s.humanCaptures}', label: 'Captures'),
                                  _StatTile(value: '${s.humanTokensHome}', label: 'Tokens home'),
                                  _StatTile(value: '${players.length}', label: 'Players'),
                                ],
                              ),
                              if (players.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                const SectionLabel('Players'),
                                GameCard(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Column(
                                    children: [
                                      for (final p in players)
                                        ListTile(
                                          leading: const Icon(Icons.person_rounded, color: AppColors.gold),
                                          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                          subtitle: Text(
                                            '${p.played} played · ${p.captures} captures',
                                            style: const TextStyle(color: AppColors.textSecondary),
                                          ),
                                          trailing: Text('${p.wins} W  ${p.losses} L', style: AppText.title(16)),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 18),
                              const SectionLabel('Recent matches'),
                              for (final m in _history)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _MatchRow(match: m),
                                ),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.leaderboard_rounded, size: 64, color: AppColors.textSecondary),
        const SizedBox(height: 12),
        Text('No games yet', style: AppText.title(24)),
        const SizedBox(height: 6),
        const Text(
          'Finish a game and your wins, streaks and match history will show up here.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ],
    ),
  );
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => GameCard(
    padding: const EdgeInsets.all(8),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          child: Text(value, style: AppText.title(26, color: AppColors.gold)),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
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
    final date =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final won = match.mode == GameMode.vsComputer ? (match.humanWonVsComputer ? 'Won' : 'Lost') : null;
    return GameCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(match.mode.label, style: AppText.title(16)),
              if (won != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: (won == 'Won' ? const Color(0xFF22B573) : AppColors.danger).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    won,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: won == 'Won' ? const Color(0xFF63E3A6) : const Color(0xFFFF8A8E),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Text(
                formatDuration(match.durationMs),
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(date, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final p in match.participants)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${ordinal(p.rank)} ', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: p.color.base, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text(p.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
