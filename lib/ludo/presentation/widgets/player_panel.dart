import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../domain/models/player.dart';
import 'dice_view.dart';
import 'ludo_colors.dart';

/// A seat card beside the board: avatar, name, tokens home and (on this
/// player's turn) the interactive die.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({
    super.key,
    required this.player,
    required this.active,
    required this.height,
    required this.mirrored,
    required this.diceValue,
    required this.rolling,
    this.onRoll,
  });

  final LudoPlayer player;
  final bool active;
  final double height;

  /// Right-hand panels put the die on the inner (left) side.
  final bool mirrored;
  final int? diceValue;
  final bool rolling;
  final VoidCallback? onRoll;

  @override
  Widget build(BuildContext context) {
    final color = player.color;
    final avatar = height * 0.62;
    final diceSize = height * 0.56;
    final finished = player.finishRank != null;

    final info = Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: mirrored ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(player.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title(height * 0.2)),
          SizedBox(height: height * 0.05),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < kTokensPerPlayer; i++)
                Container(
                  width: height * 0.1,
                  height: height * 0.1,
                  margin: EdgeInsets.only(right: height * 0.035),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < player.tokensHome ? color.light : Colors.white.withValues(alpha: 0.12),
                    border: Border.all(color: color.light.withValues(alpha: 0.6), width: 1),
                  ),
                ),
            ],
          ),
          SizedBox(height: height * 0.04),
          Text(
            player.isComputer ? 'CPU · ${player.difficulty.label}' : 'Player',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: height * 0.13, color: AppColors.textSecondary),
          ),
        ],
      ),
    );

    final avatarWidget = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: avatar,
          height: avatar,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [color.light, color.dark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: Icon(
            player.isComputer ? Icons.smart_toy_rounded : Icons.person_rounded,
            color: Colors.white,
            size: avatar * 0.58,
          ),
        ),
        if (finished)
          Positioned(
            right: -4,
            bottom: -4,
            child: _RankBadge(rank: player.finishRank!, size: avatar * 0.5),
          ),
      ],
    );

    // The dice slot only takes space on the active seat, leaving room for names.
    final showDice = active && !finished;
    final dice = AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      width: showDice ? diceSize * 1.15 : 0,
      height: diceSize * 1.15,
      child: OverflowBox(
        maxWidth: diceSize * 1.15,
        minWidth: diceSize * 1.15,
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
            child: showDice
                ? DiceView(
                    key: const ValueKey('dice'),
                    value: diceValue,
                    rolling: rolling,
                    color: color,
                    size: diceSize,
                    onTap: onRoll,
                  )
                : SizedBox.square(key: const ValueKey('empty'), dimension: diceSize),
          ),
        ),
      ),
    );

    final children = [avatarWidget, SizedBox(width: height * 0.1), info, dice];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      height: height,
      padding: EdgeInsets.symmetric(horizontal: height * 0.12),
      decoration: BoxDecoration(
        color: active ? AppColors.surfaceHigh : AppColors.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(height * 0.28),
        border: Border.all(color: active ? color.light : AppColors.outline, width: active ? 2.5 : 1),
        boxShadow: active
            ? [BoxShadow(color: color.base.withValues(alpha: 0.45), blurRadius: 18, spreadRadius: 1)]
            : const [],
      ),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: active || finished ? 1 : 0.72,
        child: Row(children: mirrored ? children.reversed.toList() : children),
      ),
    );
  }
}

class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.rank, required this.size});
  final int rank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = switch (rank) {
      1 => AppColors.gold,
      2 => const Color(0xFFD5DCE8),
      3 => const Color(0xFFE09A5B),
      _ => AppColors.textSecondary,
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Text('$rank', style: AppText.title(size * 0.55, color: const Color(0xFF2B1A00))),
    );
  }
}

/// Keeps the layout stable where a colour is not playing.
class EmptySeat extends StatelessWidget {
  const EmptySeat({super.key, required this.height});
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(height: height);
}
