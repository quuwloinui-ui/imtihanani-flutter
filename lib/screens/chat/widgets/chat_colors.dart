import 'package:material_ui/material_ui.dart';

// Small structural adapter keeps visual widgets independent from ThemeProvider's concrete color class.
class AppThemeColorsAdapter {
  final Color primary;
  final Color surface;
  final Color border;
  final Color onPrimary;
  final Color muted;
  final Color text;
  final Color background;
  final Color warning;
  final Color error;

  const AppThemeColorsAdapter({
    required this.primary,
    required this.surface,
    required this.border,
    required this.onPrimary,
    required this.muted,
    required this.text,
    required this.background,
    required this.warning,
    required this.error,
  });
}
