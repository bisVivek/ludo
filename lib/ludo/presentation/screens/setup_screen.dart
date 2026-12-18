import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../application/game_factory.dart';
import '../../domain/models/game_state.dart';
import '../../domain/models/ludo_rules.dart';
import '../../domain/models/player.dart';
import '../../domain/models/player_color.dart';
import '../widgets/common.dart';
import '../widgets/ludo_colors.dart';
import 'game_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.mode});

  final GameMode mode;

  static Route<void> route(GameMode mode) => MaterialPageRoute(builder: (_) => SetupScreen(mode: mode));

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _Seat {
  _Seat({required this.color, required String name, required this.kind, required this.difficulty})
    : name = TextEditingController(text: name);

  PlayerColor color;
  final TextEditingController name;
  PlayerKind kind;
  AiDifficulty difficulty;
}

const _defaultColors = {
  2: [PlayerColor.red, PlayerColor.yellow],
  3: [PlayerColor.red, PlayerColor.green, PlayerColor.yellow],
  4: [PlayerColor.red, PlayerColor.green, PlayerColor.yellow, PlayerColor.blue],
};

class _SetupScreenState extends State<SetupScreen> {
  late GameMode _mode = widget.mode;
  int _count = 2;
  final List<_Seat> _seats = [];
  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    _count = _mode == GameMode.vsComputer ? 4 : 2;
    _resetSeats();
  }

  @override
  void dispose() {
    for (final s in _seats) {
      s.name.dispose();
    }
    super.dispose();
  }

  String _defaultName(int seat, PlayerKind kind, PlayerColor color) {
    final settings = AppScope.of(context).settings.settings;
    if (kind == PlayerKind.computer) return '${color.label} Bot';
    if (_mode == GameMode.vsComputer && seat == 0) return settings.playerName;
    return seat == 0 && settings.playerName != 'You' ? settings.playerName : 'Player ${seat + 1}';
  }

  PlayerKind _defaultKind(int seat) =>
      _mode == GameMode.vsComputer && seat > 0 ? PlayerKind.computer : PlayerKind.human;

  void _resetSeats() {
    final difficulty = AppScope.of(context).settings.settings.difficulty;
    for (final s in _seats) {
      s.name.dispose();
    }
    _seats.clear();
    final colors = _defaultColors[_count]!;
    for (var i = 0; i < _count; i++) {
      final kind = _defaultKind(i);
      _seats.add(_Seat(color: colors[i], name: _defaultName(i, kind, colors[i]), kind: kind, difficulty: difficulty));
    }
  }

  void _setCount(int count) {
    if (count == _count) return;
    final difficulty = AppScope.of(context).settings.settings.difficulty;
    setState(() {
      if (count < _count) {
        for (final s in _seats.sublist(count)) {
          s.name.dispose();
        }
        _seats.removeRange(count, _seats.length);
      } else {
        for (var i = _count; i < count; i++) {
          final used = _seats.map((s) => s.color).toSet();
          final color = _defaultColors[count]!.firstWhere(
            (c) => !used.contains(c),
            orElse: () => PlayerColor.values.firstWhere((c) => !used.contains(c)),
          );
          final kind = _defaultKind(i);
          _seats.add(_Seat(color: color, name: _defaultName(i, kind, color), kind: kind, difficulty: difficulty));
        }
      }
      _count = count;
    });
  }

  void _setMode(GameMode mode) {
    if (mode == _mode) return;
    setState(() {
      _mode = mode;
      _resetSeats();
    });
  }

  void _pickColor(int seat, PlayerColor color) {
    setState(() {
      final other = _seats.indexWhere((s) => s.color == color);
      final previous = _seats[seat].color;
      if (other >= 0 && other != seat) {
        _seats[other].color = previous;
        _renameBot(other);
      }
      _seats[seat].color = color;
      _renameBot(seat);
    });
  }

  void _renameBot(int seat) {
    final s = _seats[seat];
    if (s.kind == PlayerKind.computer && s.name.text.endsWith(' Bot')) {
      s.name.text = '${s.color.label} Bot';
    }
  }

  void _setKind(int seat, PlayerKind kind) {
    setState(() {
      final s = _seats[seat];
      s.kind = kind;
      s.name.text = _defaultName(seat, kind, s.color);
    });
  }

  Future<void> _start() async {
    final services = AppScope.of(context);
    final navigator = Navigator.of(context);
    if (services.games.hasSave) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text('Start a new game?', style: AppText.title(22)),
          content: const Text(
            'This replaces your unfinished saved game.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Start')),
          ],
        ),
      );
      if (ok != true) return;
    }

    final setups = <PlayerSetup>[];
    for (var i = 0; i < _seats.length; i++) {
      final s = _seats[i];
      var name = s.name.text.trim();
      if (name.isEmpty) name = s.kind == PlayerKind.computer ? '${s.color.label} Bot' : 'Player ${i + 1}';
      if (name.length > 14) name = name.substring(0, 14);
      setups.add(PlayerSetup(color: s.color, name: name, kind: s.kind, difficulty: s.difficulty));
    }

    // Remember the main player's name for next time.
    final first = setups.first;
    final settings = services.settings.settings;
    if (_mode == GameMode.vsComputer && first.kind == PlayerKind.human && first.name != settings.playerName) {
      await services.settings.update(settings.copyWith(playerName: first.name));
    }

    final state = GameFactory.create(players: setups, mode: _mode, rules: settings.rules);
    await services.games.save(state);
    navigator.pushReplacement(GameScreen.route(state));
  }

  @override
  Widget build(BuildContext context) {
    final rules = AppScope.of(context).settings.settings.rules;
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'New Game'),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      children: [
                        _Segmented<GameMode>(
                          values: GameMode.values,
                          selected: _mode,
                          label: (m) => m.label,
                          icon: (m) => m == GameMode.vsComputer ? Icons.smart_toy_rounded : Icons.groups_rounded,
                          onChanged: _setMode,
                        ),
                        const SizedBox(height: 18),
                        const SectionLabel('Players'),
                        _Segmented<int>(
                          values: const [2, 3, 4],
                          selected: _count,
                          label: (n) => '$n Players',
                          onChanged: _setCount,
                        ),
                        const SizedBox(height: 18),
                        for (var i = 0; i < _seats.length; i++) ...[
                          _SeatCard(
                            key: ObjectKey(_seats[i]),
                            index: i,
                            seat: _seats[i],
                            onColor: (c) => _pickColor(i, c),
                            onKind: (k) => _setKind(i, k),
                            onDifficulty: (d) => setState(() => _seats[i].difficulty = d),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _RulesSummary(rules: rules),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: GameButton(label: 'Start Game', icon: Icons.play_arrow_rounded, onTap: _start),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeatCard extends StatelessWidget {
  const _SeatCard({
    super.key,
    required this.index,
    required this.seat,
    required this.onColor,
    required this.onKind,
    required this.onDifficulty,
  });

  final int index;
  final _Seat seat;
  final ValueChanged<PlayerColor> onColor;
  final ValueChanged<PlayerKind> onKind;
  final ValueChanged<AiDifficulty> onDifficulty;

  @override
  Widget build(BuildContext context) {
    final isCpu = seat.kind == PlayerKind.computer;
    return GameCard(
      borderColor: seat.color.base.withValues(alpha: 0.8),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [seat.color.light, seat.color.dark]),
                ),
                child: Icon(isCpu ? Icons.smart_toy_rounded : Icons.person_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: seat.name,
                  maxLength: 14,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(counterText: '', hintText: 'Seat ${index + 1} name'),
                ),
              ),
              const SizedBox(width: 10),
              _KindToggle(kind: seat.kind, onChanged: onKind),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Flexible(
                child: Text(
                  'Colour',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              ),
              const SizedBox(width: 12),
              for (final c in PlayerColor.values)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Pressable(
                    onTap: () => onColor(c),
                    child: Semantics(
                      label: '${c.label}${c == seat.color ? ', selected' : ''}',
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: c.base,
                          shape: BoxShape.circle,
                          border: Border.all(color: c == seat.color ? Colors.white : Colors.transparent, width: 3),
                          boxShadow: c == seat.color
                              ? [BoxShadow(color: c.base.withValues(alpha: 0.7), blurRadius: 10)]
                              : const [],
                        ),
                        child: c == seat.color ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: isCpu
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        const Text('Skill', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                        const SizedBox(width: 22),
                        Expanded(
                          child: _Segmented<AiDifficulty>(
                            values: AiDifficulty.values,
                            selected: seat.difficulty,
                            label: (d) => d.label,
                            onChanged: onDifficulty,
                            compact: true,
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _KindToggle extends StatelessWidget {
  const _KindToggle({required this.kind, required this.onChanged});
  final PlayerKind kind;
  final ValueChanged<PlayerKind> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(PlayerKind k, IconData icon, String tip) {
      final selected = kind == k;
      return Tooltip(
        message: tip,
        child: Pressable(
          onTap: () => onChanged(k),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.gold : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: selected ? const Color(0xFF3A2400) : AppColors.textSecondary),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.backgroundBottom.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          option(PlayerKind.human, Icons.person_rounded, 'Human'),
          option(PlayerKind.computer, Icons.smart_toy_rounded, 'Computer'),
        ],
      ),
    );
  }
}

class _Segmented<T> extends StatelessWidget {
  const _Segmented({
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.icon,
    this.compact = false,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final IconData Function(T)? icon;
  final ValueChanged<T> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: [
          for (final v in values)
            Expanded(
              child: Pressable(
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: EdgeInsets.symmetric(vertical: compact ? 8 : 12),
                  decoration: BoxDecoration(
                    color: v == selected ? AppColors.gold : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[
                        Icon(
                          icon!(v),
                          size: 18,
                          color: v == selected ? const Color(0xFF3A2400) : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          label(v),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: compact ? 13 : 15,
                            color: v == selected ? const Color(0xFF3A2400) : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RulesSummary extends StatelessWidget {
  const _RulesSummary({required this.rules});
  final LudoRules rules;

  @override
  Widget build(BuildContext context) {
    final isClassic = rules == LudoRules.classic;
    final entry = (rules.entryRolls.toList()..sort()).join(' or ');
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          const Icon(Icons.rule_rounded, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isClassic
                  ? 'Classic rules · change house rules in Settings'
                  : 'House rules · enter on $entry${rules.blockades ? ' · blockades' : ''} · edit in Settings',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
