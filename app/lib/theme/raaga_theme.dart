import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Original SWARAA visual identity: Black & Light Yellow palette.
/// Light (default): Soft sunlit light-yellow background with jet-black typography,
/// obsidian floating dock/mini-player, and warm yellow highlights.
/// Dark: Matte obsidian black with soft light-yellow ambient glow and accents.
class RaagaColors {
  // Core Black & Light Yellow Palette
  static const Color midnight = Color(0xFF0C0C0A);
  static const Color obsidian = Color(0xFF141411);
  static const Color plumSurface = Color(0xFF1C1B16);
  static const Color plumElevated = Color(0xFF26241C);
  static const Color wineDeep = Color(0xFF332D14);
  static const Color burgundy = Color(0xFF423A18);
  static const Color saffron = Color(0xFFF5C518);      // Signature sunlit yellow accent
  static const Color amberGlow = Color(0xFFFFE57F);    // Soft light yellow highlight
  static const Color amethyst = Color(0xFF1A1915);     // Rich matte black secondary
  static const Color violetSoft = Color(0xFF2E2B1E);
  static const Color ivory = Color(0xFFFFFBE8);        // Crisp light-cream yellow ink on dark
  static const Color mutedRose = Color(0xFFD6CAA0);    // Warm muted yellow-grey
  static const Color hairlineDark = Color(0x28FFE57F);

  // Semantic
  static const Color success = Color(0xFF1B8A5A);
  static const Color warning = Color(0xFFB7791F);
  static const Color danger = Color(0xFFD64545);
  static const Color previewBadge = Color(0xFF8B6B00);

  // Light "Sunlit Black & Yellow" Palette (DEFAULT)
  static const Color lightBg = Color(0xFFFFFBE6);      // Soft light yellow background
  static const Color lightSurface = Color(0xFFFFFFFF); // Crisp card surface
  static const Color lightElevated = Color(0xFFFFF3BF);// Light butter-yellow elevated surface
  static const Color lightText = Color(0xFF11110E);    // Jet black text
  static const Color lightMuted = Color(0xFF4E4938);   // Warm dark charcoal muted text
  static const Color lightAccent = Color(0xFF11110E);  // Matte black primary control with yellow ink
  static const Color hairlineLight = Color(0x1F11110E);

  // Signature Black & Light Yellow Gradients
  static const LinearGradient heroBackdrop = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF232016), Color(0xFF14130F), Color(0xFF0A0A08)],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFE57F), Color(0xFFF5C518)],
  );

  static const LinearGradient amethystGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2B281B), Color(0xFF11110E)],
  );

  static const LinearGradient dockGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xF01B1A14), Color(0xFA0E0E0B)],
  );

  static LinearGradient cardGradient(Color accent) => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFF3BF), Color(0xFFFFFFFF)],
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
      bodySmall: base.bodySmall?.copyWith(color: secondary.withValues(alpha: 0.88)),
      labelLarge: base.labelLarge?.copyWith(color: primary, fontWeight: FontWeight.w700),
      labelSmall: base.labelSmall?.copyWith(color: secondary, letterSpacing: 0.4),
    );
  }

  /// Kept for compatibility with any metadata helper calls.
  static TextStyle telugu({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double height = 1.4,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color ?? RaagaColors.lightText,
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
        primary: RaagaColors.amberGlow,
        onPrimary: RaagaColors.midnight,
        secondary: RaagaColors.saffron,
        onSecondary: RaagaColors.midnight,
        surface: RaagaColors.plumSurface,
        onSurface: RaagaColors.ivory,
        error: RaagaColors.danger,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: RaagaColors.amberGlow),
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
          borderSide: const BorderSide(color: RaagaColors.amberGlow, width: 1.5),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: RaagaColors.amberGlow,
        inactiveTrackColor: Colors.white.withValues(alpha: 0.16),
        thumbColor: RaagaColors.saffron,
        overlayColor: RaagaColors.amberGlow.withValues(alpha: 0.2),
        trackHeight: 4,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: RaagaColors.plumSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: RaagaColors.obsidian,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: RaagaColors.amberGlow),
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
        primary: RaagaColors.lightText,
        onPrimary: RaagaColors.amberGlow,
        secondary: RaagaColors.saffron,
        onSecondary: RaagaColors.lightText,
        surface: RaagaColors.lightSurface,
        onSurface: RaagaColors.lightText,
        error: RaagaColors.danger,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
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
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: RaagaColors.lightSurface,
        hintStyle: const TextStyle(color: RaagaColors.lightMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: RaagaColors.hairlineLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: RaagaColors.hairlineLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: RaagaColors.lightText, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: RaagaColors.lightElevated,
        selectedColor: RaagaColors.lightText,
        labelStyle: const TextStyle(color: RaagaColors.lightText, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(color: RaagaColors.amberGlow, fontWeight: FontWeight.w700),
        side: const BorderSide(color: RaagaColors.hairlineLight),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: RaagaColors.lightText,
        inactiveTrackColor: RaagaColors.lightText.withValues(alpha: 0.16),
        thumbColor: RaagaColors.saffron,
        overlayColor: RaagaColors.saffron.withValues(alpha: 0.22),
        trackHeight: 4,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: RaagaColors.lightBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: RaagaColors.lightText,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: RaagaColors.amberGlow),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
