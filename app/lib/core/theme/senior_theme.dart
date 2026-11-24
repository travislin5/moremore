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

/// Authentic Apple / iOS HIG-inspired clean, high-contrast senior theme.
class SeniorTheme {
  const SeniorTheme._();

  // Soft Cornflower Blue + Soft Dusk Lavender palette (calm, gentle Japanese lifestyle vibe)
  static const Color primary = Color(0xFF3B78B8); // Soft Cornflower Blue
  static const Color primaryDark = Color(0xFF2B5C91);
  static const Color primarySoft = Color(0xFFEEF4FA); // Soft sky mist tint
  static const Color background = Color(0xFFF7F9FC); // Clean airy off-white
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF1E242B); // Crisp slate-charcoal
  static const Color inkSecondary = Color(0xFF5A6470);
  static const Color border = Color(0xFFE2E8F0);
  static const Color cardBorder = Color(0xFFCBD5E1);

  // Clean semantic accents
  static const Color availableBg = Color(0xFFEEF4FA);
  static const Color availableFg = Color(0xFF2B5C91);

  // Enrolled / Confirmed — Soft Dusk Lavender (twilight harmony with Soft Sunset Orange)
  static const Color enrolledBg = Color(0xFFF3F0F9);
  static const Color enrolledAccent = Color(0xFF7D6BA8);
  static const Color enrolledFg = Color(0xFF594982);

  static const Color warningBg = Color(0xFFFFF4E5); // iOS System Orange tint
  static const Color warningFg = Color(0xFFC96A00);

  static const Color fullBg = Color(0xFFE5E5EA); // iOS System Gray 5
  static const Color fullFg = Color(0xFF636366);

  static const Color dangerBg = Color(0xFFFFEBEA); // iOS System Red tint
  static const Color dangerFg = Color(0xFFD70015);

  // Curated soft-saturation per-category palette: (softBg, textFg, activeSolid, icon)
  static (Color bg, Color fg, Color solid, IconData icon) categoryStyle(
    String category,
  ) {
    return switch (category) {
      '數位科技' => (
          const Color(0xFFEBF3FA),
          const Color(0xFF2B5C8A),
          const Color(0xFF4E86B8),
          Icons.smartphone_rounded,
        ),
      '運動保健' => (
          const Color(0xFFEAF5EE),
          const Color(0xFF2B6B49),
          const Color(0xFF4B966D),
          Icons.self_improvement_rounded,
        ),
      '藝文手作' => (
          const Color(0xFFF9EDF2),
          const Color(0xFF8E3B5E),
          const Color(0xFFB56284),
          Icons.palette_rounded,
        ),
      '生活保健' => (
          const Color(0xFFFBF3E4),
          const Color(0xFF8F5A1C),
          const Color(0xFFC98B3B),
          Icons.soup_kitchen_rounded,
        ),
      _ => (
          primarySoft,
          primaryDark,
          primary,
          Icons.auto_awesome_rounded,
        ),
    };
  }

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
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: ink,
          letterSpacing: -0.2,
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: -0.4,
          height: 1.25,
        ),
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: ink,
          letterSpacing: -0.3,
          height: 1.3,
        ),
        headlineSmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: ink,
          letterSpacing: -0.2,
          height: 1.35,
        ),
        titleLarge: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: ink,
          height: 1.35,
        ),
        titleMedium: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: ink,
          height: 1.4,
        ),
        bodyLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w400,
          color: ink,
          height: 1.45,
        ),
        bodyMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w400,
          color: inkSecondary,
          height: 1.45,
        ),
        labelLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(120, 56),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          backgroundColor: surface,
          minimumSize: const Size(120, 56),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: const BorderSide(color: border, width: 1.4),
          textStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border, width: 0.8),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        labelStyle: const TextStyle(fontSize: 17, color: inkSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 78,
        backgroundColor: const Color(0xF5FFFFFF),
        indicatorColor: primarySoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 17,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primary : inkSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 28,
            color: selected ? primary : inkSecondary,
          );
        }),
      ),
    );
  }
}
