import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../domain/models/game_state.dart';
import '../../domain/models/ludo_rules.dart';
import '../../domain/models/player.dart';
import '../../domain/models/player_color.dart';
import '../widgets/common.dart';
import '../widgets/ludo_colors.dart';
import 'popups.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.mode, this.players});

  final GameMode mode;

  /// Initial number of seats; defaults to 4 against the computer, 2 otherwise.
  final int? players;

  static Route<void> route(GameMode mode, {int? players}) => MaterialPageRoute(
    builder: (_) => SetupScreen(mode: mode, players: players),
  );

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
  bool _starting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    _count = (widget.players ?? (_mode == GameMode.vsComputer ? 4 : 2)).clamp(2, 4);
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
    if (_starting) return;
    _starting = true;
    try {
      final services = AppScope.of(context);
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
      if (!mounted) return;
      await launchGame(context, setups, _mode, replace: true);
    } finally {
      _starting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final rules = AppScope.of(context).settings.settings.rules;
    return Scaffold(
      body: SkyBackground(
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
                        GameCard(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  for (final m in GameMode.values) ...[
                                    if (m != GameMode.values.first) const SizedBox(width: 8),
                                    Expanded(
                                      child: ChoiceChipButton(
                                        label: m.label,
                                        selected: m == _mode,
                                        onTap: () => _setMode(m),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  for (final n in const [2, 3, 4]) ...[
                                    if (n != 2) const SizedBox(width: 8),
                                    Expanded(
                                      child: ChoiceChipButton(
                                        label: '$n Players',
                                        selected: n == _count,
                                        onTap: () => _setCount(n),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        const SectionLabel('Seats'),
                        for (var i = 0; i < _seats.length; i++) ...[
                          _SeatCard(
                            key: ObjectKey(_seats[i]),
                            index: i,
                            isOwner: _mode == GameMode.vsComputer && i == 0 && _seats[i].kind == PlayerKind.human,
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
    this.isOwner = false,
  });

  final int index;
  final _Seat seat;
  final ValueChanged<PlayerColor> onColor;
  final ValueChanged<PlayerKind> onKind;
  final ValueChanged<AiDifficulty> onDifficulty;

  /// The device owner's seat shows their profile avatar.
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final isCpu = seat.kind == PlayerKind.computer;
    return GameCard(
      borderColor: seat.color.light,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isOwner)
                Builder(
                  builder: (context) {
                    final s = AppScope.of(context).settings.settings;
                    return PlayerAvatar.profile(iconIndex: s.avatarIcon, colorIndex: s.avatarColor, size: 42);
                  },
                )
              else
                PlayerAvatar.seat(seat: seat.color, computer: isCpu, size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: seat.name,
                  maxLength: 14,
                  textCapitalization: TextCapitalization.words,
                  style: AppText.body(15),
                  decoration: InputDecoration(counterText: '', hintText: 'Seat ${index + 1} name'),
                ),
              ),
              const SizedBox(width: 8),
              _KindToggle(kind: seat.kind, onChanged: onKind),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final c in PlayerColor.values)
                ColorDot(color: c, selected: c == seat.color, size: 32, onTap: () => onColor(c)),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: isCpu
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        for (final d in AiDifficulty.values) ...[
                          if (d != AiDifficulty.values.first) const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChipButton(
                              label: d.label,
                              selected: d == seat.difficulty,
                              onTap: () => onDifficulty(d),
                            ),
                          ),
                        ],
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
          child: Semantics(
            selected: selected,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              decoration: BoxDecoration(
                color: selected ? AppColors.purple : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 20, color: selected ? Colors.white : AppColors.inkSoft),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.cardInner,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white, width: 2),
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

class _RulesSummary extends StatelessWidget {
  const _RulesSummary({required this.rules});
  final LudoRules rules;

  @override
  Widget build(BuildContext context) {
    final isClassic = rules == LudoRules.classic;
    final entry = (rules.entryRolls.toList()..sort()).join(' or ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          const Icon(Icons.rule_rounded, size: 18, color: AppColors.ink),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isClassic
                  ? 'Classic rules · change house rules in Settings'
                  : 'House rules · enter on $entry${rules.blockades ? ' · blockades' : ''} · edit in Settings',
              style: AppText.body(13),
            ),
          ),
        ],
      ),
    );
  }
}
