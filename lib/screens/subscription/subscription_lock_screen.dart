import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../widgets/status_tag.dart';
import 'subscription_lock_controller.dart';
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
  final _nameCtrl = TextEditingController();
  final _cardPinCtrl = TextEditingController();
  final _cardLast4Ctrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  late final SubscriptionLockController _ctrl;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    if (auth.user != null) _nameCtrl.text = auth.user!.name;
    _ctrl = SubscriptionLockController(
      authProvider: auth,
      repository: widget.repository,
      onMessage: (msg, {isError = false}) {
        if (mounted) showAppToast(context, msg, isError: isError);
      },
    )..loadStatus();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _nameCtrl.dispose();
    _cardPinCtrl.dispose();
    _cardLast4Ctrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ok = await _ctrl.submitRequest(
      fullName: _nameCtrl.text,
      cardPin: _cardPinCtrl.text,
      cardLast4: _cardLast4Ctrl.text,
      receiptNote: _noteCtrl.text,
    );
    if (ok) {
      _cardPinCtrl.clear();
      _cardLast4Ctrl.clear();
      _noteCtrl.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final user = context.watch<AuthProvider>().user;
    final code = user?.code ?? '';
    final isActive = user?.isSubscriptionActive ?? false;

    final body = ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        final method = _ctrl.method;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            SubscriptionStatusBanner(colors: c, isActive: isActive, code: code),
            const SizedBox(height: 16),
            Text('اختر طريقة التفعيل والدفع',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: c.text)),
            const SizedBox(height: 10),
            Row(
              children: [
                SubscriptionMethodChip(
                  colors: c,
                  selected: method == 'telegram',
                  label: 'تيليجرام @Mostfai0',
                  icon: Icons.send_rounded,
                  onTap: () => _ctrl.setMethod('telegram'),
                ),
                const SizedBox(width: 8),
                SubscriptionMethodChip(
                  colors: c,
                  selected: method == 'asiacell',
                  label: 'آسيا سيل',
                  icon: Icons.sim_card_rounded,
                  onTap: () => _ctrl.setMethod('asiacell'),
                ),
                const SizedBox(width: 8),
                SubscriptionMethodChip(
                  colors: c,
                  selected: method == 'mastercard',
                  label: 'ماستر كارد',
                  icon: Icons.credit_card_rounded,
                  onTap: () => _ctrl.setMethod('mastercard'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      method == 'telegram'
                          ? 'التفعيل عبر مراسلة الإدارة (@${AppConstants.adminTelegramHandle})'
                          : (method == 'asiacell'
                              ? 'التفعيل عبر تعبئة كارت آسيا سيل'
                              : 'التفعيل عبر التحويل ببطاقة الماستر كارد'),
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: c.text),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      method == 'telegram'
                          ? 'أرسل اسمك الثلاثي وكود حسابك إلى معرف التليجرام @${AppConstants.adminTelegramHandle} وسيتم تفعيل اشتراكك الشهري فوراً.'
                          : (method == 'asiacell'
                              ? 'أدخل اسمك الثلاثي ورقم كارت آسيا سيل للتحقق وفتح الاشتراك لمدة شهر كامل.'
                              : 'أدخل اسمك الثلاثي ورقم عملية التحويل أو آخر 4 أرقام من البطاقة المحوَّل منها.'),
                      style:
                          TextStyle(fontSize: 13, color: c.muted, height: 1.5),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'الاسم الثلاثي',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    if (method == 'asiacell') ...[
                      const SizedBox(height: 10),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: _cardPinCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'رقم كارت آسيا سيل (PIN)',
                            prefixIcon: Icon(Icons.pin_rounded),
                          ),
                        ),
                      ),
                    ],
                    if (method == 'mastercard') ...[
                      const SizedBox(height: 10),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: _cardLast4Ctrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText:
                                'آخر 4 أرقام من الماستر كارد / رقم الحوالة',
                            prefixIcon: Icon(Icons.credit_card_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _noteCtrl,
                        decoration: const InputDecoration(
                          labelText: 'ملاحظات إضافية أو وقت التحويل (اختياري)',
                          prefixIcon: Icon(Icons.receipt_long_rounded),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _ctrl.submitting ? null : _submit,
                      icon: _ctrl.submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(method == 'telegram'
                              ? Icons.send_rounded
                              : Icons.check_circle_outline_rounded),
                      label: Text(
                        method == 'telegram'
                            ? 'مراسلة @${AppConstants.adminTelegramHandle} وتقديم الطلب'
                            : 'إرسال طلب التفعيل',
                      ),
                      style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48)),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _ctrl.refreshing ? null : _ctrl.refresh,
                      icon: _ctrl.refreshing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded),
                      label: const Text('تحقق من حالة التفعيل الآن'),
                    ),
                  ],
                ),
              ),
            ),
            SubscriptionRequestsList(colors: c, requests: _ctrl.requests),
          ],
        );
      },
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('تفعيل الاشتراك الشهري')),
      body: body,
    );
  }
}
