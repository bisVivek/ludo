import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../domain/models/ludo_rules.dart';
import '../widgets/common.dart';

/// Explains the rules, worded to match the rule set actually in use.
class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key, required this.rules});

  final LudoRules rules;

  static Route<void> route({required LudoRules rules}) =>
      MaterialPageRoute(builder: (_) => HowToPlayScreen(rules: rules));

  @override
  Widget build(BuildContext context) {
    final entry = (rules.entryRolls.toList()..sort()).join(' or ');
    final bonuses = [
      if (rules.extraTurnOnSix) 'rolling a 6',
      if (rules.extraTurnOnCapture) 'capturing a token',
      if (rules.extraTurnOnHome) 'bringing a token home',
    ];
    final safe = [if (rules.safeStartSquares) 'coloured start squares', if (rules.safeStarSquares) 'star squares'];
    final items = <(IconData, String, String)>[
      (
        Icons.flag_rounded,
        'Goal',
        'Be the first to move all four of your tokens around the board and into the centre.',
      ),
      (
        Icons.casino_rounded,
        'Leaving the yard',
        'Roll a $entry to move a token from your yard onto your start square.',
      ),
      (
        Icons.directions_walk_rounded,
        'Moving',
        'Tap the dice, then tap a glowing token to move it by the number rolled. Tokens travel clockwise around the board.',
      ),
      if (bonuses.isNotEmpty) (Icons.replay_rounded, 'Extra rolls', 'You roll again after ${_list(bonuses)}.'),
      if (rules.maxConsecutiveSixes > 0)
        (Icons.block_rounded, 'Too many sixes', 'Rolling ${rules.maxConsecutiveSixes} sixes in a row ends your turn.'),
      (Icons.bolt_rounded, 'Capturing', 'Land exactly on an opponent\'s token to send it back to its yard.'),
      if (safe.isNotEmpty) (Icons.shield_rounded, 'Safe squares', 'Tokens on ${_list(safe)} cannot be captured.'),
      if (rules.blockades)
        (
          Icons.security_rounded,
          'Blockades',
          'Two of your tokens on one square form a wall opponents cannot land on or pass.',
        ),
      (
        Icons.home_rounded,
        'Home column',
        'After a full lap, tokens turn into their own coloured column, where opponents cannot reach them.',
      ),
      (
        Icons.adjust_rounded,
        'Finishing',
        rules.exactRollToFinish
            ? 'You need the exact number to reach the centre.'
            : 'Any roll that reaches or passes the centre finishes the token.',
      ),
      (
        Icons.emoji_events_rounded,
        'Winning',
        rules.playForAllPlacements
            ? 'The first player home wins; play continues to decide the other places.'
            : 'The first player to bring all four tokens home wins the game.',
      ),
    ];

    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'How to Play'),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final (icon, title, body) = items[i];
                        return GameCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppColors.gold.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(icon, color: AppColors.gold),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(title, style: AppText.title(18)),
                                    const SizedBox(height: 4),
                                    Text(body, style: const TextStyle(color: AppColors.textSecondary, height: 1.35)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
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

  static String _list(List<String> parts) {
    if (parts.length == 1) return parts.first;
    return '${parts.sublist(0, parts.length - 1).join(', ')} or ${parts.last}';
  }
}
