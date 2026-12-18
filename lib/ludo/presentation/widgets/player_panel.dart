import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../domain/models/player.dart';
import '../../domain/models/player_color.dart';
import 'common.dart';
import 'dice_view.dart';
import 'ludo_colors.dart';

/// A seat card beside the board: framed avatar, the player's full name, and
/// below it either the interactive die (on this player's turn) or the tokens
/// home and a short role line.
///
/// The name always gets the whole width beside the avatar; long names shrink
/// to fit instead of being cut off.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({
    super.key,
    required this.player,
    required this.active,
    required this.height,
    required this.mirrored,
    required this.diceValue,
    required this.rolling,
    this.avatar,
    this.isYou = false,
    this.onRoll,
  });

  final LudoPlayer player;
  final bool active;
  final double height;

  /// Right-hand panels put the avatar on the outer (right) side.
  final bool mirrored;
  final int? diceValue;
  final bool rolling;

  /// Custom avatar (the user's profile); defaults to a seat avatar.
  final Widget? avatar;

  /// Marks the device owner's seat with a "YOU" tag.
  final bool isYou;
  final VoidCallback? onRoll;

  @override
  Widget build(BuildContext context) {
    final color = player.color;
    final avatarSize = height * 0.66;
    final diceSize = height * 0.48;
    final finished = player.finishRank != null;
    final showDice = active && !finished;
    final align = mirrored ? CrossAxisAlignment.end : CrossAxisAlignment.start;

    final name = SizedBox(
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: mirrored ? Alignment.centerRight : Alignment.centerLeft,
        child: Text(
          player.name,
          maxLines: 1,
          style: AppText.title(height * 0.22),
          semanticsLabel: isYou ? '${player.name} (you)' : player.name,
        ),
      ),
    );

    final dots = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < kTokensPerPlayer; i++)
          Container(
            width: height * 0.11,
            height: height * 0.11,
            margin: EdgeInsets.symmetric(horizontal: height * 0.0175),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < player.tokensHome ? color.base : Colors.white,
              border: Border.all(color: i < player.tokensHome ? color.dark : AppColors.starEmpty, width: 1.2),
            ),
          ),
      ],
    );

    final role = Text(
      player.isComputer ? 'CPU · ${player.difficulty.label}' : (isYou ? 'You' : 'Player'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppText.body(height * 0.13, color: AppColors.inkSoft),
    );

    // Bottom line: the die while it is this seat's turn, otherwise progress.
    final Widget lower = showDice
        ? Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: mirrored ? TextDirection.rtl : TextDirection.ltr,
            children: [
              SizedBox.square(
                dimension: diceSize,
                child: OverflowBox(
                  maxWidth: diceSize * 1.2,
                  maxHeight: diceSize * 1.2,
                  child: DiceView(
                    key: const ValueKey('dice'),
                    value: diceValue,
                    rolling: rolling,
                    color: color,
                    size: diceSize,
                    onTap: onRoll,
                  ),
                ),
              ),
              SizedBox(width: height * 0.08),
              Flexible(
                child: FittedBox(fit: BoxFit.scaleDown, child: dots),
              ),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: align,
            children: [
              FittedBox(fit: BoxFit.scaleDown, child: dots),
              SizedBox(height: height * 0.04),
              role,
            ],
          );

    final info = Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: align,
        children: [
          name,
          SizedBox(height: height * 0.04),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(scale: anim, alignment: Alignment.center, child: child),
            ),
            layoutBuilder: (current, previous) => Stack(
              alignment: mirrored ? Alignment.centerRight : Alignment.centerLeft,
              children: [...previous, ?current],
            ),
            child: KeyedSubtree(key: ValueKey(showDice), child: lower),
          ),
        ],
      ),
    );

    final avatarWidget = Stack(
      clipBehavior: Clip.none,
      children: [
        avatar ?? PlayerAvatar.seat(seat: color, computer: player.isComputer, size: avatarSize),
        if (isYou && !finished)
          Positioned(
            left: 0,
            right: 0,
            bottom: -height * 0.08,
            child: Center(
              child: _YouTag(color: color, height: height * 0.2),
            ),
          ),
        if (finished)
          Positioned(
            right: -6,
            bottom: -6,
            child: _RankBadge(rank: player.finishRank!, size: avatarSize * 0.5),
          ),
      ],
    );

    final children = [avatarWidget, SizedBox(width: height * 0.1), info];
    return AnimatedScale(
      scale: active ? 1 : 0.96,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        height: height,
        padding: EdgeInsets.symmetric(horizontal: height * 0.1),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: active ? [Colors.white, color.tint] : const [Color(0xFFF7FBFF), AppColors.cardInner],
          ),
          borderRadius: BorderRadius.circular(height * 0.28),
          border: Border.all(color: active ? color.base : Colors.white, width: active ? 3.5 : 3),
          boxShadow: [
            if (active) BoxShadow(color: color.light.withValues(alpha: 0.9), blurRadius: 18, spreadRadius: 2),
            BoxShadow(color: AppColors.skyPattern.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 4)),
          ],
        ),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: active || finished ? 1 : 0.85,
          child: Row(children: mirrored ? children.reversed.toList() : children),
        ),
      ),
    );
  }
}

/// Small "YOU" ribbon under the owner's avatar.
class _YouTag extends StatelessWidget {
  const _YouTag({required this.color, required this.height});
  final PlayerColor color;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: EdgeInsets.symmetric(horizontal: height * 0.4),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color.base,
      borderRadius: BorderRadius.circular(height / 2),
      border: Border.all(color: Colors.white, width: 1.5),
    ),
    child: Text(
      'YOU',
      style: AppText.title(height * 0.62, color: Colors.white),
      semanticsLabel: '',
    ),
  );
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
      _ => AppColors.starEmpty,
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 4)],
      ),
      child: Text('$rank', style: AppText.title(size * 0.55, color: const Color(0xFF4A2C00))),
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
