import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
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
  final Color gold;
  final Color goldSoft;

  Color get success => ok;
  Color get warning => warn;
  Color get danger => no;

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
    this.gold = const Color(0xFFC58F36),
    this.goldSoft = const Color(0xFFFBF2E1),
  });

  LinearGradient get heroGradient => LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          primary,
          const Color(0xFF2563EB),
          const Color(0xFF0EA5E9),
        ],
      );
}

class AppTheme {
  static const Color defaultPrimary = Color(0xFF1D63DC);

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
    Color pr = dark ? const Color(0xFF60A5FA) : defaultPrimary;
    Color pt = dark ? const Color(0xFF0B1220) : Colors.white;
    Color ps = dark ? const Color(0xFF1E293B) : const Color(0xFFEBF3FF);

    if (isValidHex(customHex)) {
      pr = hexToColor(customHex!);
      for (int i = 0; i < 4 && !dark && relativeLuminance(pr) > 0.25; i++) {
        pr = mixColor(pr, Colors.black, 0.2);
      }
      if (dark && relativeLuminance(pr) < 0.12) {
        pr = mixColor(pr, Colors.white, 0.4);
      }
      pt = relativeLuminance(pr) > 0.4 ? const Color(0xFF071D17) : Colors.white;
      ps = mixColor(
        pr,
        dark ? const Color(0xFF051410) : Colors.white,
        dark ? 0.78 : 0.88,
      );
    }

    if (dark) {
      return AppThemeColors(
        bg: const Color(0xFF0B1220),
        surface: const Color(0xFF131D31),
        text: const Color(0xFFF1F5F9),
        muted: const Color(0xFF94A3B8),
        primary: pr,
        onPrimary: pt,
        primarySoft: ps,
        border: const Color(0xFF1E2D45),
        line: const Color(0xFF283A57),
        error: const Color(0xFFF87171),
        ok: const Color(0xFF34D399),
        okBg: const Color.fromRGBO(52, 211, 153, 0.14),
        warn: const Color(0xFFFBBF24),
        warnBg: const Color.fromRGBO(251, 191, 36, 0.14),
        no: const Color(0xFFF87171),
        noBg: const Color.fromRGBO(248, 113, 113, 0.14),
        gold: const Color(0xFFFBBF24),
        goldSoft: const Color.fromRGBO(251, 191, 36, 0.14),
      );
    }

    return AppThemeColors(
      bg: const Color(0xFFF4F7FC),
      surface: Colors.white,
      text: const Color(0xFF0F172A),
      muted: const Color(0xFF64748B),
      primary: pr,
      onPrimary: pt,
      primarySoft: ps,
      border: const Color(0xFFE2EAF5),
      line: const Color(0xFFD4E0F0),
      error: const Color(0xFFDC2626),
      ok: const Color(0xFF059669),
      okBg: const Color(0xFFECFDF5),
      warn: const Color(0xFFD97706),
      warnBg: const Color(0xFFFEF3C7),
      no: const Color(0xFFDC2626),
      noBg: const Color(0xFFFEE2E2),
      gold: const Color(0xFFF59E0B),
      goldSoft: const Color(0xFFFEF3C7),
    );
  }

  static ThemeData buildTheme(Brightness brightness, String? customHex) {
    final c = colorsFor(brightness, customHex);
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: c.bg,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.primary,
        onPrimary: c.onPrimary,
        secondary: c.gold,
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
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: c.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.primary, width: 1.8),
        ),
        hintStyle: TextStyle(color: c.muted.withValues(alpha: 0.8)),
        prefixIconColor: c.muted,
        suffixIconColor: c.muted,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          minimumSize: const Size(0, 46),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: GoogleFonts.cairo(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: c.surface,
          foregroundColor: c.text,
          minimumSize: const Size(0, 46),
          side: BorderSide(color: c.line),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: GoogleFonts.cairo(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.primary,
          minimumSize: const Size(0, 44),
          textStyle: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: c.bg,
        foregroundColor: c.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w800, color: c.text),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: AppGap.m),
        iconColor: c.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control)),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: Border(),
        collapsedShape: Border(),
        tilePadding: EdgeInsets.symmetric(horizontal: AppGap.m),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        side: BorderSide(color: c.border),
        shape: const StadiumBorder(),
        labelStyle: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w600, color: c.text),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: c.primarySoft,
          selectedForegroundColor: c.primary,
          side: BorderSide(color: c.line),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.dialog)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control)),
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    );
  }
}

/// مقاييس موحدة للزوايا والمسافات؛ استعملها في الشاشات الجديدة بدل الأرقام المتفرقة.
class AppRadius {
  static const card = 16.0, control = 14.0, dialog = 20.0, sheet = 24.0;
}

class AppGap {
  static const xs = 4.0, s = 8.0, m = 14.0, l = 20.0;
}
