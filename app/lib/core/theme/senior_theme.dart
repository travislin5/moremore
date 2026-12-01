import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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

    const baseTextTheme = TextTheme(
      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: ink,
        letterSpacing: 0.3,
        height: 1.32,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: ink,
        letterSpacing: 0.25,
        height: 1.35,
      ),
      headlineSmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: ink,
        letterSpacing: 0.2,
        height: 1.38,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: ink,
        letterSpacing: 0.2,
        height: 1.4,
      ),
      titleMedium: TextStyle(
        fontSize: 17.5,
        fontWeight: FontWeight.w600,
        color: ink,
        letterSpacing: 0.15,
        height: 1.42,
      ),
      bodyLarge: TextStyle(
        fontSize: 17.5,
        fontWeight: FontWeight.w400,
        color: ink,
        letterSpacing: 0.2,
        height: 1.6,
      ),
      bodyMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: inkSecondary,
        letterSpacing: 0.15,
        height: 1.5,
      ),
      labelLarge: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
    );

    final notoTextTheme = GoogleFonts.notoSansTcTextTheme(baseTextTheme);
    final notoFontFamily = GoogleFonts.notoSansTc().fontFamily;

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: notoFontFamily,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: GoogleFonts.notoSansTc(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: ink,
          letterSpacing: 0.3,
        ),
      ),
      textTheme: notoTextTheme,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(120, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          textStyle: GoogleFonts.notoSansTc(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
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
          minimumSize: const Size(120, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          side: const BorderSide(color: border, width: 1.3),
          textStyle: GoogleFonts.notoSansTc(
            fontSize: 16.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 1.5,
        shadowColor: const Color(0x140F172A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: border, width: 0.9),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        labelStyle: GoogleFonts.notoSansTc(
          fontSize: 16,
          color: inkSecondary,
        ),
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
          borderSide: const BorderSide(color: primary, width: 1.8),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 76,
        backgroundColor: const Color(0xFAFFFFFF),
        indicatorColor: primarySoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.notoSansTc(
            fontSize: 15.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primary : inkSecondary,
            letterSpacing: 0.2,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 26,
            color: selected ? primary : inkSecondary,
          );
        }),
      ),
    );
  }
}
