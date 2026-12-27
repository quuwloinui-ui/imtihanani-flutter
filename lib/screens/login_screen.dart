import '../core/utils/telegram_launcher.dart';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/config/app_config.dart';
import '../core/constants/app_constants.dart';
import '../core/l10n/app_strings.dart';
import '../core/network/api_client.dart';
import '../core/theme/theme_provider.dart';
import '../core/utils/app_log.dart';
import '../core/storage/prefs_storage.dart';
import '../models/dream_radar_model.dart';
import '../providers/auth_provider.dart';
import '../providers/dream_radar_provider.dart';
import '../widgets/dream_profession_picker.dart';
import '../widgets/legal_docs_sheet.dart';

class LoginScreen extends StatefulWidget {
  final String? initialError;
  const LoginScreen({super.key, this.initialError});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  String _selectedProv = AppConstants.iraqiGovernorates.first;
  DreamProfession _selectedProf = kIraqiDreamProfessions.first;
  bool _loading = false;
  bool _showStaffLogin = false;
  bool _acceptedTerms = false;
  String? _error;
  late final AnimationController _floatCtrl;
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4500),
    )..repeat(reverse: true);
    _termsTap = TapGestureRecognizer()
      ..onTap = () => _openLegalDoc(LegalDocType.terms);
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => _openLegalDoc(LegalDocType.privacy);
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    _floatCtrl.dispose();
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _openLegalDoc(LegalDocType type) {
    LegalDocsSheet.show(
      context,
      type,
      onAccept: () {
        if (!mounted) return;
        setState(() {
          _acceptedTerms = true;
          if (_error != null && _error!.contains('شروط الاستخدام')) {
            _error = null;
          }
        });
      },
    );
  }

  Future<void> _submitStaff() async {
    if (_loading) return;
    if (_codeCtrl.text.trim().isEmpty || _nameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'أدخل كود الكادر وكلمة المرور أو الاسم');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthProvider>();
      final theme = context.read<ThemeProvider>();
      await auth.login(_codeCtrl.text, _nameCtrl.text, theme);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e, st) {
      AppLog.error('login_screen', e, st);
      if (mounted) {
        setState(() => _error = AppStrings.connectionError);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitGoogle() async {
    if (_loading) return;
    if (!_acceptedTerms) {
      setState(
        () => _error = 'يرجى الموافقة على شروط الاستخدام وسياسة الخصوصية قبل التسجيل بحساب Google.',
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await PrefsStorage.setString(
        DreamRadarProvider.pendingProfessionKey,
        _selectedProf.id,
      );
      if (!mounted) return;
      await context.read<AuthProvider>().loginWithGoogle(
        context.read<ThemeProvider>(),
        prov: _selectedProv,
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'تعذّر تسجيل الدخول بحساب Google: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  AnimatedBuilder(
                    animation: _floatCtrl,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(
                        0,
                        -6 * Curves.easeInOut.transform(_floatCtrl.value),
                      ),
                      child: child,
                    ),
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: c.shadows,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset('assets/images/icon-192.png'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppConfig.appName,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'منصة السادس الإعدادي المتكاملة في العراق 🇮🇶',
                    style: TextStyle(
                      color: c.muted,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: c.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      '✨ تجربة مجانية كاملة لمدة 3 ساعات فور التسجيل بحساب Google',
                      style: TextStyle(
                        color: c.primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'تسجيل / دخول الطلاب',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: c.text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'كل طالب يمتلك حسابه الخاص المرتبط ببريد Google للمشاركة في الامتحانات والمسابقات والملازم.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: c.muted,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedProv,
                            decoration: const InputDecoration(
                              labelText: 'اختر محافظتك',
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                            items: AppConstants.iraqiGovernorates
                                .map(
                                  (g) => DropdownMenuItem(
                                    value: g,
                                    child: Text(g),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedProv = v);
                            },
                          ),
                          const SizedBox(height: 12),
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () async {
                              final picked =
                                  await DreamProfessionPickerSheet.show(
                                    context,
                                    selectedId: _selectedProf.id,
                                  );
                              if (picked != null && mounted) {
                                setState(() => _selectedProf = picked);
                              }
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'اختر حلمك وتخصصك المستقبلي',
                                prefixIcon: Icon(Icons.auto_awesome_rounded),
                                suffixIcon: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                ),
                              ),
                              child: Text(
                                '${_selectedProf.titlePrefix} — ${_selectedProf.professionName}',
                                style: TextStyle(
                                  color: c.text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: c.goldSoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: c.gold.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _selectedProf.icon,
                                  size: 18,
                                  color: c.gold,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'سيتم مناداتك داخل المنصة بـ: ${_selectedProf.titlePrefix} (اسمك)',
                                    style: TextStyle(
                                      color: c.gold,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: c.noBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  color: c.error,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() {
                              _acceptedTerms = !_acceptedTerms;
                              if (_acceptedTerms &&
                                  _error != null &&
                                  _error!.contains('شروط الاستخدام')) {
                                _error = null;
                              }
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: _acceptedTerms
                                    ? c.primarySoft.withValues(alpha: 0.45)
                                    : c.bg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _acceptedTerms
                                      ? c.primary.withValues(alpha: 0.6)
                                      : c.border.withValues(alpha: 0.6),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Checkbox(
                                    value: _acceptedTerms,
                                    activeColor: c.primary,
                                    visualDensity: VisualDensity.compact,
                                    onChanged: (v) => setState(() {
                                      _acceptedTerms = v ?? false;
                                      if (_acceptedTerms &&
                                          _error != null &&
                                          _error!.contains('شروط الاستخدام')) {
                                        _error = null;
                                      }
                                    }),
                                  ),
                                  Expanded(
                                    child: Text.rich(
                                      TextSpan(
                                        style: TextStyle(
                                          color: c.text,
                                          fontSize: 12.5,
                                          height: 1.5,
                                        ),
                                        children: [
                                          const TextSpan(text: 'أوافق على '),
                                          TextSpan(
                                            text: 'شروط الاستخدام',
                                            recognizer: _termsTap,
                                            style: TextStyle(
                                              color: c.primary,
                                              fontWeight: FontWeight.w800,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                          const TextSpan(text: ' و '),
                                          TextSpan(
                                            text: 'سياسة الخصوصية',
                                            recognizer: _privacyTap,
                                            style: TextStyle(
                                              color: c.primary,
                                              fontWeight: FontWeight.w800,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: _loading ? null : _submitGoogle,
                            icon: _loading
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: c.surface,
                                    ),
                                  )
                                : const Icon(
                                    Icons.g_mobiledata_rounded,
                                    size: 28,
                                  ),
                            label: const Text('الدخول / التسجيل بحساب Google'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 48),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.admin_panel_settings_outlined,
                            color: c.primary,
                          ),
                          title: const Text(
                            'دخول الكادر التعليمي والإدارة',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            'خاص بالمدرسين، المصححين، المساعدين، والإدارة',
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                          trailing: Icon(
                            _showStaffLogin
                                ? Icons.expand_less
                                : Icons.expand_more,
                          ),
                          onTap: () => setState(
                            () => _showStaffLogin = !_showStaffLogin,
                          ),
                        ),
                        if (_showStaffLogin)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: TextField(
                                    controller: _codeCtrl,
                                    textAlign: TextAlign.center,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'كود الكادر',
                                      hintText: AppStrings.codeExample,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _nameCtrl,
                                  obscureText: true,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _submitStaff(),
                                  decoration: const InputDecoration(
                                    labelText: 'كلمة المرور أو الاسم',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton(
                                  onPressed: _loading ? null : _submitStaff,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      46,
                                    ),
                                  ),
                                  child: const Text('دخول الكادر'),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '© جميع الحقوق محفوظة — منصة امتحاناتي',
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _openLegalDoc(LegalDocType.terms),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Text(
                            'شروط الاستخدام',
                            style: TextStyle(
                              color: c.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      Text('•', style: TextStyle(color: c.muted, fontSize: 12)),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _openLegalDoc(LegalDocType.privacy),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Text(
                            'سياسة الخصوصية',
                            style: TextStyle(
                              color: c.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!AppConfig.isPlayBuild) ...[
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: () => openTelegramDirect(context),
                      child: Text(
                        'الإدارة والتفعيل: @${AppConstants.adminTelegramHandle}',
                        style: TextStyle(
                          color: c.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
