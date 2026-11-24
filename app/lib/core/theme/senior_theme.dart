import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the senior's preferred in-app text size (標準 / 較大 / 最大).
class FontScaleController extends ChangeNotifier {
  static const _prefKey = 'senior_font_scale_level';

  /// 0 = 標準 (1.0x), 1 = 較大 (1.18x), 2 = 最大 (1.36x)
  int _level = 0;

  int get level => _level;

  double get scale => switch (_level) {
        1 => 1.18,
        2 => 1.36,
        _ => 1.0,
      };

  String get label => switch (_level) {
        1 => '較大',
        2 => '最大',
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

/// Modern, warm, high-contrast Material 3 theme tailored for seniors.
class SeniorTheme {
  const SeniorTheme._();

  // Warm modern editorial palette (clean airy white + warm terracotta coral)
  static const Color primary = Color(0xFFD94E1F); // Warm inviting terracotta-orange
  static const Color primaryDark = Color(0xFFB83D14);
  static const Color primarySoft = Color(0xFFFFF3ED);
  static const Color background = Color(0xFFF7F7F8); // Clean airy light grey
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF18181B); // Crisp modern charcoal
  static const Color inkSecondary = Color(0xFF52525B);
  static const Color border = Color(0xFFE4E4E7);
  static const Color cardBorder = Color(0xFFE4E4E7);

  // Clean, harmonious semantic status colors
  static const Color availableBg = Color(0xFFECFDF3);
  static const Color availableFg = Color(0xFF067647);

  static const Color enrolledBg = Color(0xFFEFF6FF);
  static const Color enrolledFg = Color(0xFF1D4ED8);

  static const Color warningBg = Color(0xFFFFFBEB);
  static const Color warningFg = Color(0xFFB45309);

  static const Color fullBg = Color(0xFFF4F4F5);
  static const Color fullFg = Color(0xFF52525B);

  static const Color dangerBg = Color(0xFFFEF2F2);
  static const Color dangerFg = Color(0xFFB91C1C);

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
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: 0.2,
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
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
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: ink,
          height: 1.35,
        ),
        titleLarge: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: ink,
          height: 1.35,
        ),
        titleMedium: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: ink,
          height: 1.4,
        ),
        bodyLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w500,
          color: ink,
          height: 1.5,
        ),
        bodyMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w500,
          color: inkSecondary,
          height: 1.5,
        ),
        labelLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(120, 58),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 19,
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
          minimumSize: const Size(120, 56),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: const BorderSide(color: Color(0xFFD4D4D8), width: 1.5),
          textStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 1,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        labelStyle: const TextStyle(fontSize: 17, color: inkSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD4D4D8), width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD4D4D8), width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 80,
        backgroundColor: surface,
        indicatorColor: primarySoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 18,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? primary : inkSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 30,
            color: selected ? primary : inkSecondary,
          );
        }),
      ),
    );
  }
}
