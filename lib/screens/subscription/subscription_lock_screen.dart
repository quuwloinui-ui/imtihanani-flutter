import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/telegram_launcher.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../widgets/status_tag.dart';
import 'subscription_lock_controller.dart';
import 'renewal.dart';
import 'widgets/subscription_sections.dart';

class SubscriptionLockScreen extends StatefulWidget {
  final bool embedded;
  final AuthRepository? repository;
  const SubscriptionLockScreen({
    super.key,
    this.embedded = true,
    this.repository,
  });

  @override
  State<SubscriptionLockScreen> createState() => _SubscriptionLockScreenState();
}

class _SubscriptionLockScreenState extends State<SubscriptionLockScreen> {
  late final SubscriptionLockController _ctrl;
  final _codeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _ctrl = SubscriptionLockController(
      authProvider: auth,
      repository: widget.repository,
      onMessage: (msg, {isError = false}) {
        if (mounted) showAppToast(context, msg, isError: isError);
      },
    )..loadStatus();
  }

  String get _draft => _ctrl.renewalRef.isEmpty
      ? 'مرحباً، أود تفعيل أو تجديد اشتراكي في امتحاناتي.'
      : renewalMessage(_ctrl.renewalRef);

  Future<void> _renew() => openTelegramDirect(context, text: _draft);

  @override
  void dispose() {
    _codeCtrl.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final user = context.watch<AuthProvider>().user;
    final code = user?.code ?? '';
    final isActive = (user?.subStatus ?? '') == 'active';

    final body = ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            SubscriptionStatusBanner(colors: c, isActive: isActive, code: code),
            const SizedBox(height: 16),
            if (AppConfig.isPlayBuild)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: c.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isActive ? 'حالة الحساب' : 'تفعيل الحساب',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: c.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isActive
                            ? 'حسابك فعّال حالياً. يمكنك الضغط على زر التحديث أدناه للتحقق من أحدث حالة لحسابك.'
                            : 'انتهت فترة التجربة المجانية. يرجى مراجعة الإدارة لتفعيل حسابك ثم اضغط على زر التحديث أدناه.',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: c.muted,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: _ctrl.refreshing ? null : _ctrl.refresh,
                        icon: _ctrl.refreshing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded),
                        label: const Text('تحديث حالة الحساب'),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.vpn_key_rounded, color: c.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'تفعيل الحساب برمز المدير',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: c.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'أدخل رمز التفعيل الذي أرسله لك المدير، أو انتظر موافقة المدير مباشرة ثم اضغط تحديث.',
                        style: TextStyle(
                          fontSize: 13,
                          color: c.muted,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _codeCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'رمز التفعيل الشهري',
                          hintText: 'أدخل الرمز المرسل من المدير',
                          prefixIcon: Icon(Icons.password_rounded),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: _ctrl.redeeming
                            ? null
                            : () async {
                                final ok = await _ctrl.redeemCode(
                                  _codeCtrl.text,
                                );
                                if (ok && context.mounted && !widget.embedded) {
                                  Navigator.pop(context);
                                }
                              },
                        icon: _ctrl.redeeming
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check_circle_outline_rounded),
                        label: const Text('تفعيل بالرمز'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.send_rounded, color: c.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'لتفعيل اشتراكك راسل المعرف @${AppConstants.adminTelegramHandle}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: c.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'يتم التسجيل وتوليد الرمز باسمك أو اسمك المستعار من المالك، ويتغيّر الرمز شهرياً عند كل تفعيل على نفس حساب Google الخاص بك.',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: c.muted,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: c.primary.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: _renew,
                                child: Text(
                                  '@${AppConstants.adminTelegramHandle}',
                                  textDirection: TextDirection.ltr,
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: c.primary,
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'نسخ المعرف',
                              icon: Icon(Icons.copy_rounded, color: c.primary),
                              onPressed: () {
                                Clipboard.setData(
                                  const ClipboardData(
                                    text:
                                        '@${AppConstants.adminTelegramHandle}',
                                  ),
                                );
                                showAppToast(
                                  context,
                                  'تم نسخ المعرف @${AppConstants.adminTelegramHandle}',
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'جدد اشتراكك',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                      ),
                      const Text(
                        'اختر وسيلة التواصل ثم اضغط إرسال لتأكيد الطلب.',
                      ),
                      ElevatedButton.icon(
                        onPressed: _renew,
                        icon: const Icon(Icons.send_rounded),
                        label: const Text(
                          'مراسلة @${AppConstants.adminTelegramHandle} على تيليجرام',
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () =>
                            openWhatsAppDirect(context, text: _draft),
                        icon: const Icon(Icons.chat_outlined),
                        label: const Text('مراسلة الإدارة على واتساب'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _ctrl.refreshing ? null : _ctrl.refresh,
                        icon: _ctrl.refreshing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded),
                        label: const Text('تحديث حالة الاشتراك'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('الاشتراك والتفعيل')),
      body: body,
    );
  }
}
