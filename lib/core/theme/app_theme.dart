import 'package:flutter/material.dart';

/// Design tokens for the bright, casual "sky" look.
class AppColors {
  const AppColors._();

  // Sky background.
  static const skyTop = Color(0xFF3D97E8);
  static const skyMid = Color(0xFF7CCBFA);
  static const skyBottom = Color(0xFF55AEF0);
  static const skyPattern = Color(0xFF1E64B4);

  // Purple chrome (headers, top bar, round buttons).
  static const purple = Color(0xFF6B6BF2);
  static const purpleLight = Color(0xFF8E90FF);
  static const purpleDark = Color(0xFF4A46C9);
  static const purpleEdge = Color(0xFF34309E);

  // Light card bodies.
  static const card = Color(0xFFF2F8FF);
  static const cardInner = Color(0xFFDDEBFF);
  static const cardBorder = Colors.white;

  // Text.
  static const ink = Color(0xFF26306B);
  static const inkSoft = Color(0xFF6575A8);
  static const outline = Color(0xFF1B2366);

  // Accents.
  static const gold = Color(0xFFFFC93C);
  static const goldDark = Color(0xFFE59A12);
  static const star = Color(0xFFFFD23F);
  static const starEmpty = Color(0xFFB9C6E4);

  // Board.
  static const boardBase = Color(0xFFFFFCF5);
  static const boardLine = Color(0xFFD8D1C1);

  static const danger = Color(0xFFE5484D);
  static const success = Color(0xFF2BB24C);
}

/// Glossy button palettes: (light top, base, bottom edge).
enum GlossColor {
  green(Color(0xFF7BEA6A), Color(0xFF2FBF3A), Color(0xFF1C8A26)),
  orange(Color(0xFFFFCB5C), Color(0xFFFF9A1F), Color(0xFFCC6A00)),
  blue(Color(0xFF8DB8FF), Color(0xFF4F7DF5), Color(0xFF2E4FC2)),
  red(Color(0xFFFF8A80), Color(0xFFEF3E46), Color(0xFFB01E2A)),
  purple(Color(0xFFA5A7FF), Color(0xFF6B6BF2), Color(0xFF3F3BB8)),
  gold(Color(0xFFFFE27A), Color(0xFFFFC21F), Color(0xFFC98A00));

  const GlossColor(this.light, this.base, this.edge);
  final Color light;
  final Color base;
  final Color edge;
}

class AppText {
  const AppText._();

  static const display = 'LilitaOne';

  /// Chunky display text (titles, buttons, numbers).
  static TextStyle title(double size, {Color color = AppColors.ink}) =>
      TextStyle(fontFamily: display, fontSize: size, color: color, height: 1.1, letterSpacing: 0.4);

  /// Bold body text for cards.
  static TextStyle body(double size, {Color color = AppColors.ink, FontWeight weight = FontWeight.w700}) =>
      TextStyle(fontSize: size, color: color, fontWeight: weight, height: 1.3);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.light(
    primary: AppColors.purple,
    onPrimary: Colors.white,
    secondary: AppColors.success,
    surface: AppColors.card,
    onSurface: AppColors.ink,
    error: AppColors.danger,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: Brightness.light);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.skyTop,
    textTheme: base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    iconTheme: const IconThemeData(color: AppColors.ink),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.success : AppColors.starEmpty,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      hintStyle: const TextStyle(color: AppColors.inkSoft),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.cardInner, width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.cardInner, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.purple, width: 2),
      ),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.purple),
    tooltipTheme: const TooltipThemeData(
      decoration: BoxDecoration(color: AppColors.purpleDark, borderRadius: BorderRadius.all(Radius.circular(8))),
    ),
  );
}

String formatDuration(int ms) {
  final d = Duration(milliseconds: ms);
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

String ordinal(int n) => switch (n) {
  1 => '1st',
  2 => '2nd',
  3 => '3rd',
  _ => '${n}th',
};
