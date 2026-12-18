import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../data/settings_repository.dart';
import '../../domain/models/ludo_rules.dart';
import '../../domain/models/player.dart';
import '../widgets/common.dart';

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
      body: GameBackground(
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
                              child: TextField(
                                controller: _name,
                                maxLength: 14,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Your name',
                                  counterText: '',
                                  prefixIcon: Icon(Icons.person_rounded),
                                ),
                                onChanged: (v) {
                                  final name = v.trim();
                                  if (name.isNotEmpty) set(s.copyWith(playerName: name));
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                            const SectionLabel('Sound & feel'),
                            GameCard(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(
                                children: [
                                  _SwitchRow(
                                    icon: Icons.volume_up_rounded,
                                    title: 'Sound effects',
                                    value: s.soundEnabled,
                                    onChanged: (v) => set(s.copyWith(soundEnabled: v)),
                                  ),
                                  _SwitchRow(
                                    icon: Icons.vibration_rounded,
                                    title: 'Vibration',
                                    value: s.vibrationEnabled,
                                    onChanged: (v) => set(s.copyWith(vibrationEnabled: v)),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            const SectionLabel('Gameplay'),
                            GameCard(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(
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
                            ),
                            const SizedBox(height: 16),
                            const SectionLabel('House rules (new games)'),
                            GameCard(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(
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
                            ),
                            const SizedBox(height: 20),
                            GameButton(
                              label: 'Reset to defaults',
                              icon: Icons.settings_backup_restore_rounded,
                              style: GameButtonStyle.ghost,
                              height: 50,
                              onTap: () async {
                                await controller.reset();
                                _name?.text = controller.settings.playerName;
                              },
                            ),
                            const SizedBox(height: 16),
                            const Center(
                              child: Text(
                                'Works fully offline · no account, no ads, no tracking',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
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

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      value: value,
      onChanged: (v) {
        AppScope.of(context).tapFeedback();
        onChanged(v);
      },
      secondary: Icon(icon, color: AppColors.gold),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.gold),
              const SizedBox(width: 16),
              Expanded(
                child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final v in values)
                ChoiceChip(
                  label: Text(label(v)),
                  selected: v == selected,
                  onSelected: (_) {
                    AppScope.of(context).tapFeedback();
                    onChanged(v);
                  },
                  selectedColor: AppColors.gold,
                  labelStyle: TextStyle(
                    color: v == selected ? const Color(0xFF3A2400) : AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  showCheckmark: false,
                  side: const BorderSide(color: AppColors.outline),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
