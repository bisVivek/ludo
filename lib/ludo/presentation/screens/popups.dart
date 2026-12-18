import 'dart:math';

import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../application/game_factory.dart';
import '../../domain/models/game_state.dart';
import '../../domain/models/player.dart';
import '../../domain/models/player_color.dart';
import '../widgets/common.dart';
import '../widgets/ludo_colors.dart';
import 'game_screen.dart';
import 'how_to_play_screen.dart';
import 'settings_screen.dart';
import 'setup_screen.dart';

/// Starts a game, asking first if it would replace an unfinished save.
/// Returns once the player comes back from the game (or at once when
/// [replace] swaps the current screen for the game).
Future<void> launchGame(BuildContext context, List<PlayerSetup> players, GameMode mode, {bool replace = false}) async {
  final services = AppScope.of(context);
  final navigator = Navigator.of(context);
  if (services.games.hasSave) {
    final ok = await confirmPopup(
      context,
      title: 'New Game?',
      message: 'This replaces your unfinished saved game.',
      confirmLabel: 'Start',
      confirmColor: GlossColor.green,
    );
    if (!ok) return;
  }
  final state = GameFactory.create(players: players, mode: mode, rules: services.settings.settings.rules);
  await services.games.save(state);
  if (replace) {
    navigator.pushReplacement(GameScreen.route(state));
  } else {
    await navigator.push(GameScreen.route(state));
  }
}

/// The opposite seat first, then the rest clockwise: how bots fill a table.
List<PlayerColor> opponentColors(PlayerColor me, int count) {
  final order = [
    PlayerColor.values[(me.index + 2) % 4],
    PlayerColor.values[(me.index + 1) % 4],
    PlayerColor.values[(me.index + 3) % 4],
  ];
  if (count == 2) return [order[1], order[0]];
  return order.take(count).toList();
}

// =============================================================================
// Quick play
// =============================================================================

/// "Level card" style popup to start a game in two taps.
Future<void> showQuickPlay(BuildContext context, GameMode mode) =>
    showGamePopup<void>(context, builder: (_) => _QuickPlayPopup(mode: mode));

class _QuickPlayPopup extends StatefulWidget {
  const _QuickPlayPopup({required this.mode});
  final GameMode mode;

  @override
  State<_QuickPlayPopup> createState() => _QuickPlayPopupState();
}

class _QuickPlayPopupState extends State<_QuickPlayPopup> {
  late AiDifficulty _difficulty;
  late int _count;
  PlayerColor _color = PlayerColor.red;
  bool _init = false;

  bool get _vsCpu => widget.mode == GameMode.vsComputer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    _difficulty = AppScope.of(context).settings.settings.difficulty;
    _count = _vsCpu ? 3 : 2; // bots vs. people
  }

  List<PlayerSetup> _players() {
    final settings = AppScope.of(context).settings.settings;
    if (_vsCpu) {
      return [
        PlayerSetup(color: _color, name: settings.playerName),
        for (final c in opponentColors(_color, _count))
          PlayerSetup(color: c, name: '${c.label} Bot', kind: PlayerKind.computer, difficulty: _difficulty),
      ];
    }
    final colors = [_color, ...opponentColors(_color, _count - 1)];
    return [
      for (var i = 0; i < colors.length; i++)
        PlayerSetup(
          color: colors[i],
          name: i == 0 && settings.playerName != 'You' ? settings.playerName : 'Player ${i + 1}',
        ),
    ];
  }

  Future<void> _play() async {
    final navigator = Navigator.of(context);
    final players = _players();
    final root = navigator.context;
    navigator.pop();
    await launchGame(root, players, widget.mode);
  }

  void _customise() {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(SetupScreen.route(widget.mode, players: _vsCpu ? _count + 1 : _count));
  }

  @override
  Widget build(BuildContext context) {
    return GamePopup(
      title: _vsCpu ? 'vs Computer' : 'Pass & Play',
      onClose: () => Navigator.pop(context),
      child: Column(
        children: [
          if (_vsCpu) ...[
            StarTrio(filled: _difficulty.index + 1, size: 50),
            const SizedBox(height: 4),
            Text('Computer skill', style: AppText.body(14, color: AppColors.inkSoft)),
            const SizedBox(height: 8),
            _ChoiceRow<AiDifficulty>(
              values: AiDifficulty.values,
              selected: _difficulty,
              label: (d) => d.label,
              onChanged: (d) => setState(() => _difficulty = d),
            ),
            const SizedBox(height: 14),
          ],
          _Inset(
            title: _vsCpu ? 'Opponents' : 'Players',
            child: _ChoiceRow<int>(
              values: _vsCpu ? const [1, 2, 3] : const [2, 3, 4],
              selected: _count,
              label: (n) => _vsCpu ? '$n bot${n > 1 ? 's' : ''}' : '$n',
              onChanged: (n) => setState(() => _count = n),
            ),
          ),
          const SizedBox(height: 12),
          _Inset(
            title: _vsCpu ? 'Your colour' : 'First player',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final c in PlayerColor.values)
                  ColorDot(color: c, selected: c == _color, onTap: () => setState(() => _color = c)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: GameButton(label: 'Customize', color: GlossColor.orange, height: 52, onTap: _customise),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GameButton(
                  label: 'Play',
                  color: GlossColor.green,
                  height: 52,
                  icon: Icons.play_arrow_rounded,
                  onTap: _play,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Recessed light-blue panel inside a popup, with a small caption.
class _Inset extends StatelessWidget {
  const _Inset({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    decoration: BoxDecoration(
      color: AppColors.cardInner,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: Column(
      children: [
        Text(title, style: AppText.body(14, color: AppColors.inkSoft)),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );
}

/// Row of small glossy choice chips.
class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({required this.values, required this.selected, required this.label, required this.onChanged});

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final v in values) ...[
        if (v != values.first) const SizedBox(width: 8),
        Expanded(
          child: ChoiceChipButton(label: label(v), selected: v == selected, onTap: () => onChanged(v)),
        ),
      ],
    ],
  );
}

/// A compact selectable pill: orange when selected, white otherwise.
class ChoiceChipButton extends StatelessWidget {
  const ChoiceChipButton({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = GlossColor.orange;
    return Pressable(
      onTap: onTap,
      child: Semantics(
        selected: selected,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 40,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: selected ? [c.light, c.base] : const [Colors.white, Color(0xFFEAF2FF)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? c.edge : AppColors.starEmpty, width: 2),
            boxShadow: [BoxShadow(color: (selected ? c.edge : AppColors.starEmpty), offset: const Offset(0, 3))],
          ),
          child: selected
              ? OutlinedText(label, size: 16, stroke: c.edge, depth: 0)
              : Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title(16, color: AppColors.inkSoft),
                ),
        ),
      ),
    );
  }
}

/// A colour swatch used to pick a seat colour.
class ColorDot extends StatelessWidget {
  const ColorDot({super.key, required this.color, required this.selected, required this.onTap, this.size = 38});
  final PlayerColor color;
  final bool selected;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Semantics(
      label: '${color.label}${selected ? ', selected' : ''}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(center: const Alignment(-0.3, -0.4), colors: [color.light, color.base, color.dark]),
          border: Border.all(
            color: selected ? Colors.white : Colors.white.withValues(alpha: 0.6),
            width: selected ? 4 : 2,
          ),
          boxShadow: [
            if (selected) BoxShadow(color: color.base, blurRadius: 10, spreadRadius: 1),
            BoxShadow(color: Colors.black.withValues(alpha: 0.2), offset: const Offset(0, 2), blurRadius: 3),
          ],
        ),
        child: selected ? Icon(Icons.check_rounded, color: Colors.white, size: size * 0.55) : null,
      ),
    ),
  );
}

// =============================================================================
// Game options
// =============================================================================

Future<void> showGameOptions(BuildContext context) =>
    showGamePopup<void>(context, builder: (_) => const _OptionsPopup());

class _OptionsPopup extends StatelessWidget {
  const _OptionsPopup();

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).settings;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.settings;
        final navigator = Navigator.of(context);
        return GamePopup(
          title: 'Game Option',
          onClose: () => navigator.pop(),
          child: Column(
            children: [
              GameButton(
                label: s.soundEnabled ? 'Sound: On' : 'Sound: Off',
                icon: s.soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                color: s.soundEnabled ? GlossColor.green : GlossColor.blue,
                height: 52,
                onTap: () => controller.update(s.copyWith(soundEnabled: !s.soundEnabled)),
              ),
              const SizedBox(height: 10),
              GameButton(
                label: s.vibrationEnabled ? 'Vibration: On' : 'Vibration: Off',
                icon: s.vibrationEnabled ? Icons.vibration_rounded : Icons.mobile_off_rounded,
                color: s.vibrationEnabled ? GlossColor.green : GlossColor.blue,
                height: 52,
                onTap: () => controller.update(s.copyWith(vibrationEnabled: !s.vibrationEnabled)),
              ),
              const SizedBox(height: 10),
              GameButton(
                label: 'Help',
                icon: Icons.help_outline_rounded,
                height: 52,
                onTap: () {
                  navigator.pop();
                  navigator.push(HowToPlayScreen.route(rules: s.rules));
                },
              ),
              const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: _Dashes()),
              GameButton(
                label: 'Profile',
                icon: Icons.person_rounded,
                color: GlossColor.orange,
                height: 52,
                onTap: () {
                  navigator.pop();
                  showProfile(navigator.context);
                },
              ),
              const SizedBox(height: 10),
              GameButton(
                label: 'Settings',
                icon: Icons.tune_rounded,
                color: GlossColor.red,
                height: 52,
                onTap: () {
                  navigator.pop();
                  navigator.push(SettingsScreen.route());
                },
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text('100% offline · no ads', style: AppText.body(12, color: AppColors.purple)),
                  Text('Ver 1.0.0', style: AppText.body(12, color: AppColors.inkSoft)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Dashes extends StatelessWidget {
  const _Dashes();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(
        (box.maxWidth / 14).floor(),
        (_) => Container(width: 7, height: 2, color: AppColors.starEmpty),
      ),
    ),
  );
}

// =============================================================================
// Profile
// =============================================================================

Future<void> showProfile(BuildContext context) => showGamePopup<void>(context, builder: (_) => const _ProfilePopup());

class _ProfilePopup extends StatefulWidget {
  const _ProfilePopup();

  @override
  State<_ProfilePopup> createState() => _ProfilePopupState();
}

class _ProfilePopupState extends State<_ProfilePopup> {
  TextEditingController? _name;
  late int _icon;
  late int _color;
  final _random = Random();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_name != null) return;
    final s = AppScope.of(context).settings.settings;
    _name = TextEditingController(text: s.playerName);
    _icon = s.avatarIcon % kAvatarCount;
    _color = s.avatarColor % kAvatarColors.length;
  }

  @override
  void dispose() {
    _name?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final controller = AppScope.of(context).settings;
    final navigator = Navigator.of(context);
    final name = _name!.text.trim();
    await controller.update(
      controller.settings.copyWith(
        playerName: name.isEmpty ? controller.settings.playerName : name,
        avatarIcon: _icon,
        avatarColor: _color,
      ),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return GamePopup(
      title: 'Profile',
      onClose: () => Navigator.pop(context),
      badge: PlayerAvatar.profile(
        iconIndex: _icon,
        colorIndex: _color,
        size: 88,
        badge: Tooltip(
          message: 'Random avatar',
          child: Pressable(
            onTap: () => setState(() {
              _icon = _random.nextInt(kAvatarCount);
              _color = _random.nextInt(kAvatarColors.length);
            }),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.danger,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Colors.white, width: 2.5),
              ),
              child: const Icon(Icons.casino_rounded, color: Colors.white, size: 18),
            ),
          ),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text('NAME:', style: AppText.title(16, color: AppColors.purple)),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _name,
                  maxLength: 14,
                  textCapitalization: TextCapitalization.words,
                  style: AppText.body(16),
                  decoration: const InputDecoration(
                    counterText: '',
                    suffixIcon: Icon(Icons.edit_rounded, color: AppColors.success, size: 20),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < kAvatarColors.length; i++)
                Pressable(
                  onTap: () => setState(() => _color = i),
                  child: Semantics(
                    label: 'Avatar colour ${i + 1}${i == _color ? ', selected' : ''}',
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: kAvatarColors[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i == _color ? AppColors.gold : Colors.white,
                          width: i == _color ? 4 : 2,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.cardInner,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (var i = 0; i < kAvatarCount; i++)
                  Pressable(
                    onTap: () => setState(() => _icon = i),
                    child: Semantics(
                      label: 'Avatar ${i + 1}${i == _icon ? ', selected' : ''}',
                      excludeSemantics: true,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: i == _icon ? AppColors.gold : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: CustomPaint(painter: AvatarFacePainter(AvatarFace.at(i), kAvatarColors[_color])),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GameButton(label: 'Save', color: GlossColor.green, height: 52, onTap: _save),
        ],
      ),
    );
  }
}
