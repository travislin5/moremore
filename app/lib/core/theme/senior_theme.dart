import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the senior's preferred in-app text size (標準 / 大字 / 特大).
class FontScaleController extends ChangeNotifier {
  static const _prefKey = 'senior_font_scale_level';

  /// 0 = 標準 (1.0x), 1 = 大字 (1.18x), 2 = 特大 (1.36x)
  int _level = 0;

  int get level => _level;

  double get scale => switch (_level) {
        1 => 1.18,
        2 => 1.36,
        _ => 1.0,
      };

  String get label => switch (_level) {
        1 => '大字',
        2 => '特大',
        _ => '標準',
      };

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt(_prefKey);
    if (saved != null && saved >= 0 && saved <= 2) {
      _level = saved;
      notifyListeners();
    }
  }

  Future<void> setLevel(int level) async {
    final clamped = level.clamp(0, 2);
    if (_level == clamped) return;
    _level = clamped;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefKey, _level);
  }

  Future<void> cycle() => setLevel((_level + 1) % 3);
}

/// High-contrast (WCAG AAA-oriented), large-print Material 3 theme for seniors.
class SeniorTheme {
  const SeniorTheme._();

  // Core palette — warm cream canvas so white cards have unmistakable separation.
  static const Color primary = Color(0xFF0B5D56); // 7.6:1 contrast with white
  static const Color primaryDark = Color(0xFF084742);
  static const Color background = Color(0xFFF4F1EA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF0F172A); // Deep charcoal (17:1 on white)
  static const Color inkSecondary = Color(0xFF334155); // 9.5:1 on white
  static const Color border = Color(0xFFCBD5E1);
  static const Color cardBorder = Color(0xFF94A3B8);

  // Distinct semantic status bands (high contrast + colorblind-safe with icons)
  static const Color availableBg = Color(0xFFDCFCE7);
  static const Color availableFg = Color(0xFF14532D);

  static const Color enrolledBg = Color(0xFFDBEAFE); // Distinct Royal Blue
  static const Color enrolledFg = Color(0xFF1E3A8A);

  static const Color warningBg = Color(0xFFFEF3C7); // Amber for low seats / review
  static const Color warningFg = Color(0xFF78350F);

  static const Color fullBg = Color(0xFFE2E8F0);
  static const Color fullFg = Color(0xFF334155);

  static const Color dangerBg = Color(0xFFFEE2E2);
  static const Color dangerFg = Color(0xFF991B1B);

  static ThemeData build() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
      primary: primary,
      onPrimary: Colors.white,
      surface: surface,
      onSurface: ink,
      error: dangerFg,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 2,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w900,
          color: ink,
          letterSpacing: 0.4,
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w900,
          color: ink,
          height: 1.3,
        ),
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: ink,
          height: 1.35,
        ),
        headlineSmall: TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.w800,
          color: ink,
          height: 1.35,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: ink,
          height: 1.35,
        ),
        titleMedium: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: ink,
          height: 1.4,
        ),
        bodyLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w500,
          color: ink,
          height: 1.5,
        ),
        bodyMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: inkSecondary,
          height: 1.5,
        ),
        labelLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(120, 60),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: surface,
          minimumSize: const Size(120, 58),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: const BorderSide(color: inkSecondary, width: 1.8),
          textStyle: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 3,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: cardBorder, width: 1.2),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        labelStyle: const TextStyle(fontSize: 18, color: inkSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 2.4),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 84,
        backgroundColor: surface,
        indicatorColor: availableBg,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 19,
            fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
            color: selected ? primaryDark : inkSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 32,
            color: selected ? primaryDark : inkSecondary,
          );
        }),
      ),
    );
  }
}
