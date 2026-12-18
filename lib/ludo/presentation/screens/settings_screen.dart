import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../data/settings_repository.dart';
import '../../domain/models/ludo_rules.dart';
import '../../domain/models/player.dart';
import '../widgets/common.dart';
import 'popups.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const SettingsScreen());

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  TextEditingController? _name;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _name ??= TextEditingController(text: AppScope.of(context).settings.settings.playerName);
  }

  @override
  void dispose() {
    _name?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).settings;
    return Scaffold(
      body: SkyBackground(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Settings'),
              Expanded(
                child: ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) {
                    final s = controller.settings;
                    final r = s.rules;
                    void set(AppSettings next) => controller.update(next);
                    void rule(LudoRules next) => set(s.copyWith(rules: next));
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          children: [
                            const SectionLabel('Profile'),
                            GameCard(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Pressable(
                                    onTap: () => showProfile(context),
                                    child: PlayerAvatar.profile(
                                      iconIndex: s.avatarIcon,
                                      colorIndex: s.avatarColor,
                                      size: 50,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextField(
                                      controller: _name,
                                      maxLength: 14,
                                      textCapitalization: TextCapitalization.words,
                                      style: AppText.body(16),
                                      decoration: const InputDecoration(labelText: 'Your name', counterText: ''),
                                      onChanged: (v) {
                                        final name = v.trim();
                                        if (name.isNotEmpty) set(s.copyWith(playerName: name));
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            const SectionLabel('Sound & feel'),
                            _Group(
                              children: [
                                _SwitchRow(
                                  icon: Icons.volume_up_rounded,
                                  tint: GlossColor.green,
                                  title: 'Sound effects',
                                  value: s.soundEnabled,
                                  onChanged: (v) => set(s.copyWith(soundEnabled: v)),
                                ),
                                _SwitchRow(
                                  icon: Icons.vibration_rounded,
                                  tint: GlossColor.green,
                                  title: 'Vibration',
                                  value: s.vibrationEnabled,
                                  onChanged: (v) => set(s.copyWith(vibrationEnabled: v)),
                                ),
                                _SwitchRow(
                                  icon: Icons.view_in_ar_rounded,
                                  tint: GlossColor.orange,
                                  title: '3D board',
                                  subtitle: 'Tilted board with standing pawns',
                                  value: s.board3d,
                                  onChanged: (v) => set(s.copyWith(board3d: v)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const SectionLabel('Gameplay'),
                            _Group(
                              children: [
                                _ChoiceRow<GameSpeed>(
                                  icon: Icons.speed_rounded,
                                  title: 'Game speed',
                                  values: GameSpeed.values,
                                  selected: s.speed,
                                  label: (v) => v.label,
                                  onChanged: (v) => set(s.copyWith(speed: v)),
                                ),
                                _ChoiceRow<AiDifficulty>(
                                  icon: Icons.smart_toy_rounded,
                                  title: 'Default computer skill',
                                  values: AiDifficulty.values,
                                  selected: s.difficulty,
                                  label: (v) => v.label,
                                  onChanged: (v) => set(s.copyWith(difficulty: v)),
                                ),
                                _SwitchRow(
                                  icon: Icons.touch_app_rounded,
                                  title: 'Auto-move',
                                  subtitle: 'Play the move for you when only one is possible',
                                  value: s.autoMoveSingleOption,
                                  onChanged: (v) => set(s.copyWith(autoMoveSingleOption: v)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const SectionLabel('House rules (new games)'),
                            _Group(
                              children: [
                                _SwitchRow(
                                  icon: Icons.login_rounded,
                                  title: 'Enter on 1 or 6',
                                  subtitle: 'Classic rules need a 6 to leave the yard',
                                  value: r.entryRolls.contains(1),
                                  onChanged: (v) => rule(r.copyWith(entryRolls: v ? {1, 6} : {6})),
                                ),
                                _SwitchRow(
                                  icon: Icons.replay_rounded,
                                  title: 'Extra roll on a 6',
                                  value: r.extraTurnOnSix,
                                  onChanged: (v) => rule(r.copyWith(extraTurnOnSix: v)),
                                ),
                                _SwitchRow(
                                  icon: Icons.block_rounded,
                                  title: 'Three 6s end the turn',
                                  value: r.maxConsecutiveSixes > 0,
                                  onChanged: (v) => rule(r.copyWith(maxConsecutiveSixes: v ? 3 : 0)),
                                ),
                                _SwitchRow(
                                  icon: Icons.bolt_rounded,
                                  title: 'Extra roll on capture',
                                  value: r.extraTurnOnCapture,
                                  onChanged: (v) => rule(r.copyWith(extraTurnOnCapture: v)),
                                ),
                                _SwitchRow(
                                  icon: Icons.home_rounded,
                                  title: 'Extra roll on reaching home',
                                  value: r.extraTurnOnHome,
                                  onChanged: (v) => rule(r.copyWith(extraTurnOnHome: v)),
                                ),
                                _SwitchRow(
                                  icon: Icons.star_rounded,
                                  title: 'Star squares are safe',
                                  value: r.safeStarSquares,
                                  onChanged: (v) => rule(r.copyWith(safeStarSquares: v)),
                                ),
                                _SwitchRow(
                                  icon: Icons.flag_rounded,
                                  title: 'Start squares are safe',
                                  value: r.safeStartSquares,
                                  onChanged: (v) => rule(r.copyWith(safeStartSquares: v)),
                                ),
                                _SwitchRow(
                                  icon: Icons.shield_rounded,
                                  title: 'Blockades',
                                  subtitle: 'Two tokens of one colour block opponents',
                                  value: r.blockades,
                                  onChanged: (v) => rule(r.copyWith(blockades: v)),
                                ),
                                _SwitchRow(
                                  icon: Icons.adjust_rounded,
                                  title: 'Exact roll to finish',
                                  value: r.exactRollToFinish,
                                  onChanged: (v) => rule(r.copyWith(exactRollToFinish: v)),
                                ),
                                _SwitchRow(
                                  icon: Icons.format_list_numbered_rounded,
                                  title: 'Play for all places',
                                  subtitle: 'Off: the game ends with the first winner',
                                  value: r.playForAllPlacements,
                                  onChanged: (v) => rule(r.copyWith(playForAllPlacements: v)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            GameButton(
                              label: 'Reset to defaults',
                              icon: Icons.settings_backup_restore_rounded,
                              color: GlossColor.red,
                              height: 50,
                              onTap: () async {
                                final ok = await confirmPopup(
                                  context,
                                  title: 'Reset?',
                                  message: 'All settings and house rules go back to their defaults.',
                                  confirmLabel: 'Reset',
                                  confirmColor: GlossColor.red,
                                );
                                if (!ok) return;
                                await controller.reset();
                                _name?.text = controller.settings.playerName;
                              },
                            ),
                            const SizedBox(height: 16),
                            Center(
                              child: Text(
                                'Works fully offline · no account, no ads, no tracking',
                                textAlign: TextAlign.center,
                                style: AppText.body(12, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GameCard(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.cardInner),
          children[i],
        ],
      ],
    ),
  );
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, this.tint = GlossColor.purple});
  final IconData icon;
  final GlossColor tint;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [tint.light, tint.base],
      ),
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: Colors.white, width: 1.5),
    ),
    child: Icon(icon, color: Colors.white, size: 20),
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.tint = GlossColor.purple,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final GlossColor tint;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      value: value,
      onChanged: (v) {
        AppScope.of(context).tapFeedback();
        onChanged(v);
      },
      secondary: _IconBadge(icon: icon, tint: tint),
      title: Text(title, style: AppText.body(15)),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: AppText.body(12, color: AppColors.inkSoft, weight: FontWeight.w600),
            ),
    );
  }
}

class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.icon,
    required this.title,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconBadge(icon: icon, tint: GlossColor.blue),
              const SizedBox(width: 16),
              Expanded(child: Text(title, style: AppText.body(15))),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final v in values) ...[
                if (v != values.first) const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChipButton(label: label(v), selected: v == selected, onTap: () => onChanged(v)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
