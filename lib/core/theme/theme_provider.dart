import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../constants/app_constants.dart';
import '../../repositories/prefs_repository.dart';
import '../storage/prefs_storage.dart';
import 'app_theme.dart';
import '../../core/utils/app_log.dart';

class ThemeProvider extends ChangeNotifier {
  String _mode = ''; // '', 'light', 'dark'
  String _themeHex = '';
  String _inkHex = '';
  List<String> _quickPhrases = [];
  Timer? _syncTimer;

  String get mode => _mode.isEmpty ? 'auto' : _mode;
  String get themeHex => _themeHex;
  Color get inkColor => AppTheme.isValidHex(_inkHex)
      ? AppTheme.hexToColor(_inkHex)
      : AppConstants.defaultInkColors.first;
  String get inkHex => AppTheme.colorToHex(inkColor);
  List<String> get quickPhrases => List.unmodifiable(_quickPhrases);

  ThemeMode get themeMode {
    if (_mode == 'light') return ThemeMode.light;
    if (_mode == 'dark') return ThemeMode.dark;
    return ThemeMode.system;
  }

  void loadFromStorage() {
    _mode = PrefsStorage.getString('thm');
    _themeHex = PrefsStorage.getString('thc');
    _inkHex = PrefsStorage.getString('ink');
    _quickPhrases = PrefsStorage.getQuickPhrases();
    notifyListeners();
  }

  AppThemeColors colors(BuildContext context) {
    final brightness = _mode == 'dark'
        ? Brightness.dark
        : _mode == 'light'
            ? Brightness.light
            : MediaQuery.platformBrightnessOf(context);
    return AppTheme.colorsFor(brightness, _themeHex);
  }

  Future<void> setMode(String m, {bool sync = true}) async {
    _mode = m == 'auto' ? '' : m;
    await PrefsStorage.setString('thm', _mode);
    notifyListeners();
    if (sync) _scheduleSync();
  }

  bool isDark(BuildContext context) =>
      _mode == 'dark' ||
      (_mode.isEmpty &&
          MediaQuery.platformBrightnessOf(context) == Brightness.dark);

  Future<void> toggleDarkLight(BuildContext context) async {
    await setMode(isDark(context) ? 'light' : 'dark');
  }

  Future<void> setThemeColor(String hex, {bool sync = true}) async {
    final lower = hex.toLowerCase();
    _themeHex =
        lower == AppTheme.colorToHex(AppTheme.defaultPrimary).toLowerCase()
            ? ''
            : lower;
    await PrefsStorage.setString('thc', _themeHex);
    notifyListeners();
    if (sync) _scheduleSync();
  }

  Future<void> setInkColor(String hex, {bool sync = true}) async {
    final lower = hex.toLowerCase();
    final defHex =
        AppTheme.colorToHex(AppConstants.defaultInkColors.first).toLowerCase();
    _inkHex = lower == defHex ? '' : lower;
    await PrefsStorage.setString('ink', _inkHex);
    notifyListeners();
    if (sync) _scheduleSync();
  }

  Future<void> resetColors() async {
    _mode = '';
    _themeHex = '';
    _inkHex = '';
    await PrefsStorage.setString('thm', '');
    await PrefsStorage.setString('thc', '');
    await PrefsStorage.setString('ink', '');
    notifyListeners();
    _scheduleSync();
  }

  Future<bool> addQuickPhrase(String phrase) async {
    final t = phrase.trim();
    if (t.isEmpty) return false;
    if (_quickPhrases.length >= 12) return false;
    if (!_quickPhrases.contains(t) &&
        !AppConstants.quickPhrasesDefault.contains(t)) {
      _quickPhrases = [..._quickPhrases, t];
      await PrefsStorage.setQuickPhrases(_quickPhrases);
      notifyListeners();
      _scheduleSync();
    }
    return true;
  }

  Future<void> removeQuickPhrase(int index) async {
    if (index < 0 || index >= _quickPhrases.length) return;
    _quickPhrases = List.from(_quickPhrases)..removeAt(index);
    await PrefsStorage.setQuickPhrases(_quickPhrases);
    notifyListeners();
    _scheduleSync();
  }

  void _scheduleSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(milliseconds: 400), () async {
      try {
        await PrefsRepository.instance.save({
          'thm': _mode,
          'thc': _themeHex,
          'ink': _inkHex,
          'qc': _quickPhrases,
        });
      } catch (e, st) {
        AppLog.error('theme_provider', e, st);
      }
    });
  }

  Future<void> syncFromServer() async {
    try {
      final res = await PrefsRepository.instance.load();
      final p = res['prefs'];
      if (p is Map<String, dynamic>) {
        _mode = (p['thm'] as String?) ?? '';
        _themeHex = (p['thc'] as String?) ?? '';
        _inkHex = (p['ink'] as String?) ?? '';
        final qc = p['qc'];
        _quickPhrases =
            qc is List ? qc.whereType<String>().take(12).toList() : [];
        await PrefsStorage.setString('thm', _mode);
        await PrefsStorage.setString('thc', _themeHex);
        await PrefsStorage.setString('ink', _inkHex);
        await PrefsStorage.setQuickPhrases(_quickPhrases);
        notifyListeners();
      } else if (_mode.isNotEmpty ||
          _themeHex.isNotEmpty ||
          _inkHex.isNotEmpty ||
          _quickPhrases.isNotEmpty) {
        _scheduleSync();
      }
    } catch (e, st) {
      AppLog.error('theme_provider', e, st);
    }
  }

  void clearOnLogout() {
    _syncTimer?.cancel();
    _mode = '';
    _themeHex = '';
    _inkHex = '';
    _quickPhrases = [];
    notifyListeners();
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }
}
