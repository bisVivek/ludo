import 'package:flutter/material.dart';

/// Visual tokens shared by every screen.
class AppColors {
  const AppColors._();

  static const backgroundTop = Color(0xFF0E1C3D);
  static const backgroundBottom = Color(0xFF07102A);
  static const surface = Color(0xFF172A55);
  static const surfaceHigh = Color(0xFF203A70);
  static const outline = Color(0x22FFFFFF);
  static const gold = Color(0xFFFFC53D);
  static const goldDark = Color(0xFFD9901A);
  static const textPrimary = Color(0xFFF6F7FB);
  static const textSecondary = Color(0xFFA9B6D6);
  static const boardBase = Color(0xFFFFFCF5);
  static const boardLine = Color(0xFFD8D1C1);
  static const danger = Color(0xFFFF5A5F);
}

class AppText {
  const AppText._();

  static const display = 'LilitaOne';

  static TextStyle title(double size, {Color color = AppColors.textPrimary}) =>
      TextStyle(fontFamily: display, fontSize: size, color: color, height: 1.1, letterSpacing: 0.5);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.gold,
    onPrimary: Color(0xFF2B1A00),
    secondary: Color(0xFF64A6FF),
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    error: AppColors.danger,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: Brightness.dark);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.backgroundBottom,
    textTheme: base.textTheme.apply(bodyColor: AppColors.textPrimary, displayColor: AppColors.textPrimary),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(fontFamily: AppText.display, fontSize: 24, color: AppColors.textPrimary),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? const Color(0xFF2B1A00) : AppColors.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.gold : AppColors.surfaceHigh,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.backgroundBottom.withValues(alpha: 0.6),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
      ),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.surface),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.surfaceHigh,
      contentTextStyle: TextStyle(color: AppColors.textPrimary),
      behavior: SnackBarBehavior.floating,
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
