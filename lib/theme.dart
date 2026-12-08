import 'package:flutter/material.dart';

class AppColors {
  static const up = Color(0xFF16C784);
  static const down = Color(0xFFEA3943);
  static const bg = Color(0xFF0B0E11);
  static const surface = Color(0xFF161A1E);
  static const surface2 = Color(0xFF1E2329);
  static const border = Color(0xFF2B3139);
  static const textDim = Color(0xFF848E9C);
  static const accent = Color(0xFFF0B90B);
  static const ma = Color(0xFFB388FF);

  static Color forChange(double v) => v >= 0 ? up : down;

  static const palette = [
    Color(0xFFF0B90B),
    Color(0xFF3D8BFD),
    Color(0xFF16C784),
    Color(0xFFB388FF),
    Color(0xFFFF7A45),
    Color(0xFF26C6DA),
    Color(0xFFEC407A),
    Color(0xFF9CCC65),
  ];
}

/// Tabular figures so live prices don't jitter horizontally.
const numStyle = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.accent,
    onPrimary: Colors.black,
    surface: AppColors.surface,
    surfaceContainerHighest: AppColors.surface2,
    outline: AppColors.border,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.accent.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface2,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
    chipTheme: const ChipThemeData(side: BorderSide(color: AppColors.border)),
  );
}
