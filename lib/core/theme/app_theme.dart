import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppThemeColors {
  final Color bg;
  final Color surface;
  final Color text;
  final Color muted;
  final Color primary;
  final Color onPrimary;
  final Color primarySoft;
  final Color border;
  final Color line;
  final Color error;
  final Color ok;
  final Color okBg;
  final Color warn;
  final Color warnBg;
  final Color no;
  final Color noBg;

  const AppThemeColors({
    required this.bg,
    required this.surface,
    required this.text,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.border,
    required this.line,
    required this.error,
    required this.ok,
    required this.okBg,
    required this.warn,
    required this.warnBg,
    required this.no,
    required this.noBg,
  });
}

class AppTheme {
  static const Color defaultPrimary = Color(0xFF0D9488);

  static bool isValidHex(String? s) =>
      s != null && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(s);

  static Color hexToColor(String hex) {
    final clean = hex.replaceFirst('#', '');
    return Color(int.parse('FF$clean', radix: 16));
  }

  static String colorToHex(Color c) {
    return '#${(c.r * 255.0).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}'
        '${(c.g * 255.0).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}'
        '${(c.b * 255.0).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}';
  }

  static Color mixColor(Color a, Color b, double t) {
    return Color.fromARGB(
      255,
      ((a.r * (1 - t) + b.r * t) * 255.0).round().clamp(0, 255),
      ((a.g * (1 - t) + b.g * t) * 255.0).round().clamp(0, 255),
      ((a.b * (1 - t) + b.b * t) * 255.0).round().clamp(0, 255),
    );
  }

  static double relativeLuminance(Color c) {
    double ch(int v) {
      final s = v / 255.0;
      return s <= 0.03928
          ? s / 12.92
          : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * ch((c.r * 255.0).round().clamp(0, 255)) +
        0.7152 * ch((c.g * 255.0).round().clamp(0, 255)) +
        0.0722 * ch((c.b * 255.0).round().clamp(0, 255));
  }

  static AppThemeColors colorsFor(Brightness brightness, String? customHex) {
    final dark = brightness == Brightness.dark;
    Color pr = dark ? const Color(0xFF00D4AA) : defaultPrimary;
    Color pt = dark ? const Color(0xFF041E19) : Colors.white;
    Color ps = dark ? const Color(0xFF0C2D27) : const Color(0xFFE6F7F5);

    if (isValidHex(customHex)) {
      pr = hexToColor(customHex!);
      for (int i = 0; i < 4 && !dark && relativeLuminance(pr) > 0.25; i++) {
        pr = mixColor(pr, Colors.black, 0.2);
      }
      if (dark && relativeLuminance(pr) < 0.12) {
        pr = mixColor(pr, Colors.white, 0.4);
      }
      pt = relativeLuminance(pr) > 0.4 ? const Color(0xFF0F1B33) : Colors.white;
      ps = mixColor(
        pr,
        dark ? const Color(0xFF0A111F) : Colors.white,
        dark ? 0.78 : 0.88,
      );
    }

    if (dark) {
      return AppThemeColors(
        bg: const Color(0xFF080C10),
        surface: const Color(0xFF10161D),
        text: const Color(0xFFF1F5F9),
        muted: const Color(0xFF8B9BB4),
        primary: pr,
        onPrimary: pt,
        primarySoft: ps,
        border: const Color(0xFF1C2530),
        line: const Color(0xFF253140),
        error: const Color(0xFFFF8087),
        ok: const Color(0xFF4FD6A0),
        okBg: const Color.fromRGBO(79, 214, 160, 0.14),
        warn: const Color(0xFFF5C15A),
        warnBg: const Color.fromRGBO(245, 193, 90, 0.14),
        no: const Color(0xFFFF8087),
        noBg: const Color.fromRGBO(255, 128, 135, 0.14),
      );
    }

    return AppThemeColors(
      bg: const Color(0xFFF6F7F4),
      surface: Colors.white,
      text: const Color(0xFF0D1512),
      muted: const Color(0xFF5A6B65),
      primary: pr,
      onPrimary: pt,
      primarySoft: ps,
      border: const Color(0xFFE2E7E4),
      line: const Color(0xFFCED6D2),
      error: const Color(0xFFC0262D),
      ok: const Color(0xFF12805C),
      okBg: const Color(0xFFDCF5EA),
      warn: const Color(0xFFA15C07),
      warnBg: const Color(0xFFFDF0D5),
      no: const Color(0xFFC0262D),
      noBg: const Color(0xFFFDE4E4),
    );
  }

  static ThemeData buildTheme(Brightness brightness, String? customHex) {
    final c = colorsFor(brightness, customHex);
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: c.bg,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.primary,
        onPrimary: c.onPrimary,
        secondary: c.primary,
        onSecondary: c.onPrimary,
        error: c.error,
        onError: Colors.white,
        surface: c.surface,
        onSurface: c.text,
      ),
    );

    final textTheme = GoogleFonts.cairoTextTheme(base.textTheme).apply(
      bodyColor: c.text,
      displayColor: c.text,
    );

    return base.copyWith(
      textTheme: textTheme,
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: c.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.primary, width: 1.8),
        ),
        hintStyle: TextStyle(color: c.muted.withValues(alpha: 0.8)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          minimumSize: const Size(0, 44),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: GoogleFonts.cairo(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: c.surface,
          foregroundColor: c.text,
          minimumSize: const Size(0, 44),
          side: BorderSide(color: c.line),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: GoogleFonts.cairo(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
