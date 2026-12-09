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
  static const Color defaultPrimary = Color(0xFF0F766E);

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
    Color pr = dark ? const Color(0xFF38B2AC) : defaultPrimary;
    Color pt = dark ? const Color(0xFF071B1A) : Colors.white;
    Color ps = dark ? const Color(0xFF163235) : const Color(0xFFE6F4F1);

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
        dark ? const Color(0xFF0F141B) : Colors.white,
        dark ? 0.78 : 0.88,
      );
    }

    if (dark) {
      return AppThemeColors(
        bg: const Color(0xFF0F141B),
        surface: const Color(0xFF171E28),
        text: const Color(0xFFE8EEF5),
        muted: const Color(0xFF94A3B8),
        primary: pr,
        onPrimary: pt,
        primarySoft: ps,
        border: const Color(0xFF232D3B),
        line: const Color(0xFF2D394A),
        error: const Color(0xFFF87171),
        ok: const Color(0xFF34D399),
        okBg: const Color.fromRGBO(52, 211, 153, 0.13),
        warn: const Color(0xFFFBBF24),
        warnBg: const Color.fromRGBO(251, 191, 36, 0.13),
        no: const Color(0xFFF87171),
        noBg: const Color.fromRGBO(248, 113, 113, 0.13),
      );
    }

    return AppThemeColors(
      bg: const Color(0xFFF7F8FA),
      surface: const Color(0xFFFFFFFF),
      text: const Color(0xFF111827),
      muted: const Color(0xFF64748B),
      primary: pr,
      onPrimary: pt,
      primarySoft: ps,
      border: const Color(0xFFE5E9F0),
      line: const Color(0xFFD5DCE6),
      error: const Color(0xFFDC2626),
      ok: const Color(0xFF059669),
      okBg: const Color(0xFFD1FAE5),
      warn: const Color(0xFFD97706),
      warnBg: const Color(0xFFFEF3C7),
      no: const Color(0xFFDC2626),
      noBg: const Color(0xFFFEE2E2),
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
      dividerTheme: DividerThemeData(
        color: c.border,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: c.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.primarySoft,
        side: BorderSide(color: c.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
        labelStyle: GoogleFonts.cairo(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: c.text,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        indicatorColor: c.primarySoft,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.cairo(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? c.primary : c.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? c.primary : c.muted,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.primary, width: 1.4),
        ),
        hintStyle: TextStyle(color: c.muted.withValues(alpha: 0.78)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          minimumSize: const Size(0, 44),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.cairo(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          minimumSize: const Size(0, 44),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.cairo(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: c.surface,
          foregroundColor: c.text,
          minimumSize: const Size(0, 44),
          side: BorderSide(color: c.border),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.cairo(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
