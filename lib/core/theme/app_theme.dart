import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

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

  bool get oled => text == Colors.white;
  Color get faint => const Color(0xFF8E8E93);
  Color get field => oled ? const Color(0xFF2C2C2E) : bg;
  Color get accent => oled ? const Color(0xFF7D7AFF) : const Color(0xFF5856D6);
  Color get accentSoft => accent.withValues(alpha: oled ? .22 : .11);
  Color get files => const Color(0xFF00A8C6);
  Color get filesSoft => files.withValues(alpha: oled ? .22 : .11);
  List<BoxShadow> get shadows => oled
      ? const []
      : const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, .04),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ];
  LinearGradient get highlight => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: oled
        ? const [Color(0xff103655), Color(0xff1c1c22), Color(0xff252646)]
        : const [Color(0xffd2eaff), Color(0xfff9fbff), Color(0xffdfe2ff)],
  );
  BoxDecoration panel({bool featured = false}) => BoxDecoration(
    color: surface,
    gradient: featured ? highlight : null,
    borderRadius: BorderRadius.circular(featured ? 26 : 24),
    boxShadow: shadows,
  );
  Widget tileIcon(IconData icon, Color tint) => Container(
    width: 38,
    height: 38,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: tint.withValues(alpha: oled ? 0.22 : .12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, color: tint, size: 21),
  );

  LinearGradient get heroGradient => highlight;
}

class AppTheme {
  static const Color defaultPrimary = Color(0xFF007AFF);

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
    Color pr = dark ? const Color(0xFF0A84FF) : defaultPrimary;
    Color pt = Colors.white;
    Color ps = pr.withValues(alpha: dark ? 0.20 : .10);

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

    final success = dark ? const Color(0xFF32D74B) : const Color(0xFF30B85A);
    final warning = dark ? const Color(0xFFFF9F0A) : const Color(0xFFFF9500);
    final danger = dark ? const Color(0xFFFF453A) : const Color(0xFFFF375F);
    final rule = dark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);
    final warm = dark
        ? warning.withValues(alpha: .18)
        : const Color(0xFFFFF4E5);
    return AppThemeColors(
      // Keep the saved custom theme canvas. The standard dark theme uses OLED black.
      bg: dark
          ? (isValidHex(customHex) ? const Color(0xFF0B1220) : Colors.black)
          : const Color(0xFFF2F2F7),
      surface: dark ? const Color(0xFF1C1C1E) : Colors.white,
      text: dark ? Colors.white : const Color(0xFF0A0A0F),
      muted: dark ? const Color(0xFFAEAEB2) : const Color(0xFF6E6E73),
      primary: pr,
      onPrimary: pt,
      primarySoft: ps,
      border: rule,
      line: rule,
      error: danger,
      ok: success,
      warn: warning,
      no: danger,
      okBg: dark ? success.withValues(alpha: .18) : const Color(0xFFE6F8EC),
      noBg: dark ? danger.withValues(alpha: .18) : const Color(0xFFFFEBEF),
      warnBg: warm,
      gold: warning,
      goldSoft: warm,
    );
  }

  static ThemeData buildTheme(Brightness brightness, String? customHex) {
    final c = colorsFor(brightness, customHex);
    final base = ThemeData(
      fontFamily: 'Cairo',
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
        secondary: c.accent,
        secondaryContainer: c.accentSoft,
        primaryContainer: c.primarySoft,
        onSurfaceVariant: c.muted,
        outline: c.line,
        outlineVariant: c.line,
        surfaceContainerHighest: c.field,
        onSecondary: c.onPrimary,
        error: c.error,
        onError: Colors.white,
        surface: c.surface,
        onSurface: c.text,
      ),
    );

    final textTheme = base.textTheme
        .apply(bodyColor: c.text, displayColor: c.text)
        .copyWith(
          headlineSmall: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: c.text,
          ),
          titleLarge: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: c.text,
          ),
          titleMedium: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: c.text,
          ),
          titleSmall: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: c.text,
          ),
          bodySmall: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: c.muted,
          ),
        );

    return base.copyWith(
      textTheme: textTheme,
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: c.border, width: .5),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.field,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        hintStyle: TextStyle(color: c.faint),
        prefixIconColor: c.muted,
        suffixIconColor: c.muted,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.text,
          foregroundColor: c.surface,
          minimumSize: const Size(0, 46),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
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
          side: BorderSide(color: c.line, width: .6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.text,
          foregroundColor: c.surface,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.primary,
          minimumSize: const Size(0, 44),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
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
        titleTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: c.text,
        ),
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: textTheme.titleSmall,
        subtitleTextStyle: textTheme.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppGap.m),
        iconColor: c.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: Border(),
        collapsedShape: Border(),
        tilePadding: EdgeInsets.symmetric(horizontal: AppGap.m),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        side: BorderSide(color: c.border, width: .5),
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: c.text,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: c.primarySoft,
          selectedForegroundColor: c.primary,
          side: BorderSide(color: c.line, width: .6),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: .5, space: 1),
    );
  }
}

/// مقاييس موحدة للزوايا والمسافات؛ استعملها في الشاشات الجديدة بدل الأرقام المتفرقة.
class AppRadius {
  static const card = 24.0, control = 14.0, dialog = 20.0, sheet = 24.0;
}

class AppGap {
  static const xs = 4.0, s = 8.0, m = 14.0, l = 20.0;
}
