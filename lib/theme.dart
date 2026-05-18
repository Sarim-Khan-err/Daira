import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class DairaTheme {
  // ─── Core palette ──────────────────────────────────────────────────────────
  // NOT pitch-black graphite. Deep navy feels alive; graphite felt dead.
  static const Color bg         = Color(0xFF0E0F14); // deep navy-black
  static const Color surface    = Color(0xFF16181F); // card surface
  static const Color surfaceAlt = Color(0xFF1E2029); // slightly lifted surface
  static const Color border     = Color(0xFF2A2D38); // subtle border
  static const Color borderFaint= Color(0xFF1D1F29); // very faint dividers

  // ─── Accent ────────────────────────────────────────────────────────────────
  // Keep orange — it's the brand. But use it with more intention.
  static const Color accent     = Color(0xFFFF7A3D); // warm, vibrant orange
  static const Color accentSoft = Color(0x1FFF7A3D); // 12% orange tint for fills
  static const Color accentMid  = Color(0x33FF7A3D); // 20% for hover states

  // ─── Social colors ─────────────────────────────────────────────────────────
  // Instagram and Twitter succeed because specific actions have specific colors.
  static const Color likeRed    = Color(0xFFFF4D6D); // hearts
  static const Color streakFire = Color(0xFFFF9500); // streak emoji / counter
  static const Color successGreen= Color(0xFF30D158); // completion checkmarks
  static const Color mutedBlue  = Color(0xFF5E8CBA); // following indicator

  // ─── Text ──────────────────────────────────────────────────────────────────
  static const Color textPrimary   = Color(0xFFF2F2F7);
  static const Color textSecondary = Color(0xFF8E8E93);
  static const Color textTertiary  = Color(0xFF48484A);

  // ─── Theme ─────────────────────────────────────────────────────────────────
  static ThemeData get dark {
    // Status bar: light icons on dark background
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarBrightness: Brightness.dark,
      statusBarIconBrightness: Brightness.light,
    ));

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        primary: accent,
        secondary: streakFire,
        surface: surface,
        onPrimary: Colors.white,
        onSurface: textPrimary,
      ),

      // Cards feel lifted but not heavy
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border, width: 0.5),
        ),
      ),

      // AppBar: transparent, no elevation — content scrolls beneath it
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: textPrimary),
        titleTextStyle: GoogleFonts.inter(
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),

      // Bottom nav: minimal, clean
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: accent,
        unselectedItemColor: textTertiary,
        showSelectedLabels: false,
        showUnselectedLabels: false,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),

      // Dividers are extremely subtle
      dividerTheme: const DividerThemeData(
        color: borderFaint,
        thickness: 0.5,
        space: 0,
      ),

      // Input fields (search, text entry)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceAlt,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border, width: 0.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border, width: 0.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: accent, width: 1),
        ),
        hintStyle: const TextStyle(color: textTertiary, fontSize: 15),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),

      // Typography: Inter is the right call — feels premium, readable, social
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).copyWith(
        displayLarge: GoogleFonts.inter(
          color: textPrimary, fontWeight: FontWeight.w800, fontSize: 32, letterSpacing: -1.0),
        titleLarge: GoogleFonts.inter(
          color: textPrimary, fontWeight: FontWeight.w700, fontSize: 20, letterSpacing: -0.4),
        titleMedium: GoogleFonts.inter(
          color: textPrimary, fontWeight: FontWeight.w600, fontSize: 16, letterSpacing: -0.2),
        bodyLarge: GoogleFonts.inter(
          color: textPrimary, fontWeight: FontWeight.w400, fontSize: 15, height: 1.5),
        bodyMedium: GoogleFonts.inter(
          color: textSecondary, fontWeight: FontWeight.w400, fontSize: 14, height: 1.5),
        bodySmall: GoogleFonts.inter(
          color: textTertiary, fontWeight: FontWeight.w400, fontSize: 12),
        labelLarge: GoogleFonts.inter(
          color: textPrimary, fontWeight: FontWeight.w600, fontSize: 14),
      ),
    );
  }
}

// ─── Shared text styles (use these directly, not Theme.of(context).textTheme) ──
// These prevent typos in repeated style declarations across screens.
class DairaText {
  static TextStyle get displayName => GoogleFonts.inter(
    color: DairaTheme.textPrimary, fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: -0.2);

  static TextStyle get username => GoogleFonts.inter(
    color: DairaTheme.textSecondary, fontWeight: FontWeight.w400, fontSize: 13);

  static TextStyle get timestamp => GoogleFonts.inter(
    color: DairaTheme.textTertiary, fontWeight: FontWeight.w400, fontSize: 12);

  static TextStyle get challengeTitle => GoogleFonts.inter(
    color: DairaTheme.textPrimary, fontWeight: FontWeight.w700, fontSize: 17, letterSpacing: -0.3);

  static TextStyle get taskLabel => GoogleFonts.inter(
    color: DairaTheme.accent, fontWeight: FontWeight.w600, fontSize: 13);

  static TextStyle get statNumber => GoogleFonts.inter(
    color: DairaTheme.textPrimary, fontWeight: FontWeight.w800, fontSize: 22, letterSpacing: -0.5);

  static TextStyle get statLabel => GoogleFonts.inter(
    color: DairaTheme.textSecondary, fontWeight: FontWeight.w500, fontSize: 11);

  static TextStyle get streakCount => GoogleFonts.inter(
    color: DairaTheme.streakFire, fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: -0.3);

  static TextStyle get caption => GoogleFonts.inter(
    color: DairaTheme.textSecondary, fontWeight: FontWeight.w400, fontSize: 14, height: 1.5);
}

// ─── Shared decoration helpers ──────────────────────────────────────────────
class DairaDecor {
  // Standard card container
  static BoxDecoration get card => const BoxDecoration(
    color: DairaTheme.surface,
    borderRadius: BorderRadius.all(Radius.circular(16)),
    border: Border.fromBorderSide(BorderSide(color: DairaTheme.border, width: 0.5)),
  );

  // Slightly elevated — for story rings, headers
  static BoxDecoration get cardAlt => const BoxDecoration(
    color: DairaTheme.surfaceAlt,
    borderRadius: BorderRadius.all(Radius.circular(16)),
    border: Border.fromBorderSide(BorderSide(color: DairaTheme.border, width: 0.5)),
  );

  // Accent-tinted — for today's task, CTA sections
  static BoxDecoration get accentCard => BoxDecoration(
    color: DairaTheme.accentSoft,
    borderRadius: const BorderRadius.all(Radius.circular(16)),
    border: Border.fromBorderSide(BorderSide(
      color: DairaTheme.accent.withValues(alpha: 0.25), width: 0.5)),
  );

  // Orange pill — for day badge, streak tag
  static BoxDecoration get pill => BoxDecoration(
    color: DairaTheme.accentSoft,
    borderRadius: const BorderRadius.all(Radius.circular(100)),
    border: Border.fromBorderSide(BorderSide(
      color: DairaTheme.accent.withValues(alpha: 0.3), width: 0.5)),
  );
}

// ─── Primary button style ───────────────────────────────────────────────────
ButtonStyle get dairaButtonPrimary => ElevatedButton.styleFrom(
  backgroundColor: DairaTheme.accent,
  foregroundColor: Colors.white,
  elevation: 0,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
  textStyle: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: -0.2),
);
