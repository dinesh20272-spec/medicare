import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  // Primary & Accent Palette (Deep Emerald Teal + Soft Teal + Muted Cyan)
  static const Color primaryTeal = Color(0xFF007F73); // Deep Emerald Teal
  static const Color secondaryEmerald = Color(0xFF00A896); // Soft Teal
  static const Color accentCyan = Color(0xFF2A9D8F); // Muted Cyan
  static const Color secondaryBlue = accentCyan;

  // Light Mode Surfaces & Text
  static const Color softWhite = Color(0xFFF6F9FB); // Soft neutral white
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color textNavy = Color(0xFF111827); // Deep charcoal
  static const Color textSlate = Color(0xFF64748B); // Slate grey
  static const Color borderLight = Color(0xFFE5EDF2);

  // Dark Mode Surfaces & Text (dedicated dark palette, not inverted)
  static const Color primaryTealDark = Color(0xFF2DD4BF);
  static const Color darkBackground = Color(0xFF0B141A);
  static const Color darkSurface = Color(0xFF14222B);
  static const Color darkBorder = Color(0xFF223642);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  // Semantic Colors
  static const Color successGreen = Color(0xFF16A34A);
  static const Color warningAmber = Color(0xFFD97706);
  static const Color dangerRed = Color(0xFFDC2626);

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryTeal, secondaryEmerald],
  );

  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryTeal, secondaryEmerald],
  );

  static List<BoxShadow> softShadow = [
    BoxShadow(
      color: textNavy.withValues(alpha: 0.04),
      blurRadius: 14,
      offset: const Offset(0, 4),
    ),
  ];

  static ThemeData light({bool largeText = false}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryTeal,
      primary: primaryTeal,
      secondary: secondaryEmerald,
      tertiary: accentCyan,
      surface: cardWhite,
      onSurface: textNavy,
      error: dangerRed,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: softWhite,
      textTheme: _buildTextTheme(Brightness.light, largeText),
      dividerTheme: const DividerThemeData(
        color: borderLight,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: cardWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: borderLight),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: softWhite,
        foregroundColor: textNavy,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textNavy,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardWhite,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryTeal, width: 1.8),
        ),
        labelStyle: const TextStyle(color: textSlate),
        hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryTeal,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textNavy,
          minimumSize: const Size(48, 50),
          side: const BorderSide(color: borderLight, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primaryTeal,
        foregroundColor: Colors.white,
      ),
    );
  }

  static ThemeData dark({bool largeText = false}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryTealDark,
      primary: primaryTealDark,
      secondary: secondaryEmerald,
      tertiary: accentCyan,
      surface: darkSurface,
      onSurface: darkTextPrimary,
      error: dangerRed,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: darkBackground,
      textTheme: _buildTextTheme(Brightness.dark, largeText),
      dividerTheme: const DividerThemeData(
        color: darkBorder,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: darkBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBackground,
        foregroundColor: darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: darkTextPrimary,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryTealDark, width: 1.8),
        ),
        labelStyle: const TextStyle(color: darkTextSecondary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryTealDark,
          foregroundColor: darkBackground,
          minimumSize: const Size(48, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkTextPrimary,
          minimumSize: const Size(48, 50),
          side: const BorderSide(color: darkBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primaryTealDark,
        foregroundColor: darkBackground,
      ),
    );
  }

  static TextTheme _buildTextTheme(Brightness brightness, bool largeText) {
    final isLight = brightness == Brightness.light;
    final primaryColor = isLight ? textNavy : darkTextPrimary;
    final secondaryColor = isLight ? textSlate : darkTextSecondary;
    final base = isLight
        ? Typography.material2021()
            .black
            .apply(bodyColor: primaryColor, displayColor: primaryColor)
        : Typography.material2021()
            .white
            .apply(bodyColor: primaryColor, displayColor: primaryColor);
    final scale = largeText ? 1.14 : 1.0;

    return base.copyWith(
      headlineMedium: base.headlineMedium?.copyWith(
        fontSize: 26 * scale,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: primaryColor,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 19 * scale,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: primaryColor,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 16 * scale,
        fontWeight: FontWeight.w600,
        color: primaryColor,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: 15.5 * scale,
        height: 1.45,
        color: primaryColor,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 14 * scale,
        height: 1.4,
        color: secondaryColor,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontSize: 12.5 * scale,
        color: secondaryColor,
      ),
    );
  }
}
