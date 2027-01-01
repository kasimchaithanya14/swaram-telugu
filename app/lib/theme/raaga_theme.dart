import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Completely original cinematic visual identity for RAAGA:
/// Deep midnight black obsidian, velvet burgundy/wine-red gradients,
/// warm saffron-orange accents, and subtle royal amethyst highlights.
class RaagaColors {
  // Core Midnight & Wine Dark Palette
  static const Color midnight = Color(0xFF07060B);
  static const Color obsidian = Color(0xFF0F0B16);
  static const Color plumSurface = Color(0xFF171022);
  static const Color plumElevated = Color(0xFF21152C);
  static const Color wineDeep = Color(0xFF3E0C20);
  static const Color burgundy = Color(0xFF6B1432);
  static const Color saffron = Color(0xFFFF7A3D);
  static const Color amberGlow = Color(0xFFFFA552);
  static const Color amethyst = Color(0xFF9B5DE5);
  static const Color violetSoft = Color(0xFF5A189A);
  static const Color ivory = Color(0xFFFAF3ED);
  static const Color mutedRose = Color(0xFFC4A7B3);
  static const Color hairlineDark = Color(0x1FFDE8DC);

  // Semantic
  static const Color success = Color(0xFF38C98F);
  static const Color warning = Color(0xFFF6AE2D);
  static const Color danger = Color(0xFFFF5A5F);
  static const Color previewBadge = Color(0xFFB56CEB);

  // Light "Ivory Dawn" Palette
  static const Color lightBg = Color(0xFFFBF5EF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightElevated = Color(0xFFF3E9E2);
  static const Color lightText = Color(0xFF1E0D16);
  static const Color lightMuted = Color(0xFF6D505C);
  static const Color lightAccent = Color(0xFFD6511A);
  static const Color hairlineLight = Color(0x1A2E0F1D);

  // Signature Gradients
  static const LinearGradient heroBackdrop = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4A0E27), Color(0xFF220C22), Color(0xFF07060B)],
    stops: [0.0, 0.48, 1.0],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF8C42), Color(0xFFE03E52)],
  );

  static const LinearGradient amethystGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF7B2CBF), Color(0xFF3E0C20)],
  );

  static const LinearGradient dockGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xE8221329), Color(0xF5120A19)],
  );

  static LinearGradient cardGradient(Color accent) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accent.withValues(alpha: 0.34), const Color(0xFF140D1B)],
      );
}

class RaagaTheme {
  static TextTheme _buildTextTheme(Color primary, Color secondary) {
    final base = GoogleFonts.plusJakartaSansTextTheme();
    final display = GoogleFonts.soraTextTheme();
    return base.copyWith(
      displayLarge: display.displayLarge?.copyWith(color: primary, fontWeight: FontWeight.w800, letterSpacing: -1.0),
      displayMedium: display.displayMedium?.copyWith(color: primary, fontWeight: FontWeight.w700, letterSpacing: -0.6),
      headlineLarge: display.headlineLarge?.copyWith(color: primary, fontWeight: FontWeight.w700, letterSpacing: -0.4),
      headlineMedium: display.headlineMedium?.copyWith(color: primary, fontWeight: FontWeight.w700),
      titleLarge: display.titleLarge?.copyWith(color: primary, fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleMedium: base.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.w600),
      titleSmall: base.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.w600),
      bodyLarge: base.bodyLarge?.copyWith(color: primary),
      bodyMedium: base.bodyMedium?.copyWith(color: secondary),
      bodySmall: base.bodySmall?.copyWith(color: secondary.withValues(alpha: 0.85)),
      labelLarge: base.labelLarge?.copyWith(color: primary, fontWeight: FontWeight.w700),
      labelSmall: base.labelSmall?.copyWith(color: secondary, letterSpacing: 0.4),
    );
  }

  /// Helper for authentic Telugu Unicode rendering with balanced line-height.
  static TextStyle telugu({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double height = 1.4,
  }) {
    return GoogleFonts.notoSansTelugu(
      fontSize: size,
      fontWeight: weight,
      color: color ?? RaagaColors.ivory,
      height: height,
    );
  }

  static ThemeData darkTheme() {
    final textTheme = _buildTextTheme(RaagaColors.ivory, RaagaColors.mutedRose);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: RaagaColors.midnight,
      colorScheme: const ColorScheme.dark(
        primary: RaagaColors.saffron,
        onPrimary: Color(0xFF1A0805),
        secondary: RaagaColors.amethyst,
        onSecondary: Colors.white,
        surface: RaagaColors.plumSurface,
        onSurface: RaagaColors.ivory,
        error: RaagaColors.danger,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: RaagaColors.ivory),
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: RaagaColors.plumSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: RaagaColors.hairlineDark),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: RaagaColors.plumElevated,
        hintStyle: const TextStyle(color: RaagaColors.mutedRose),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: RaagaColors.hairlineDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: RaagaColors.hairlineDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: RaagaColors.saffron, width: 1.4),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: RaagaColors.saffron,
        inactiveTrackColor: Colors.white.withValues(alpha: 0.14),
        thumbColor: RaagaColors.amberGlow,
        overlayColor: RaagaColors.saffron.withValues(alpha: 0.2),
        trackHeight: 4,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: RaagaColors.plumSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: RaagaColors.plumElevated,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: RaagaColors.ivory),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static ThemeData lightTheme() {
    final textTheme = _buildTextTheme(RaagaColors.lightText, RaagaColors.lightMuted);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: RaagaColors.lightBg,
      colorScheme: const ColorScheme.light(
        primary: RaagaColors.lightAccent,
        onPrimary: Colors.white,
        secondary: RaagaColors.violetSoft,
        onSecondary: Colors.white,
        surface: RaagaColors.lightSurface,
        onSurface: RaagaColors.lightText,
        error: RaagaColors.danger,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: RaagaColors.lightText),
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: RaagaColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: RaagaColors.hairlineLight),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: RaagaColors.lightAccent,
        inactiveTrackColor: RaagaColors.lightText.withValues(alpha: 0.14),
        thumbColor: RaagaColors.lightAccent,
        trackHeight: 4,
      ),
    );
  }
}
