import '../../core/l10n/app_strings.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/user_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/group_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/status_tag.dart';

class UserDetailScreen extends StatefulWidget {
  final UserModel user;
  final List<GroupModel> groups;

  const UserDetailScreen({super.key, required this.user, required this.groups});

  @override
  State<UserDetailScreen> createState() => _UserDetailScreenState();
}

class _UserDetailScreenState extends State<UserDetailScreen> {
  late UserModel _u;
  late TextEditingController _nameCtrl;
  late TextEditingController _pwCtrl;
  late TextEditingController _provCtrl;
  late TextEditingController _pphCtrl;
  late TextEditingController _sphCtrl;
  late Set<String> _gids;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _u = widget.user;
    _nameCtrl = TextEditingController(text: _u.name);
    _pwCtrl = TextEditingController();
    _provCtrl = TextEditingController(text: _u.prov);
    _pphCtrl = TextEditingController(text: _u.pph);
    _sphCtrl = TextEditingController(text: _u.sph);
    _gids = Set<String>.from(_u.gids);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pwCtrl.dispose();
    _provCtrl.dispose();
    _pphCtrl.dispose();
    _sphCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveFull() async {
    setState(() => _saving = true);
    try {
      await UserRepository.instance.edit({
        'code': _u.code,
        'name': _nameCtrl.text.trim(),
        if (_u.role == 'student') ...{
          'prov': _provCtrl.text.trim(),
          'pph': _pphCtrl.text.trim(),
          'sph': _sphCtrl.text.trim(),
          'gids': _gids.toList(),
        },
        if (_u.role != 'student' && _pwCtrl.text.isNotEmpty) 'pw': _pwCtrl.text,
      });
      if (!mounted) return;
      showAppToast(context, AppStrings.saved);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveGroupsOnly() async {
    setState(() => _saving = true);
    try {
      await UserRepository.instance.setGroups({
        'code': _u.code,
        'set': _gids.toList(),
      });
      if (!mounted) return;
      showAppToast(context, 'تم حفظ المجموعات');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _generateCodeOnly() async {
    setState(() => _saving = true);
    try {
      final res = await AuthRepository.instance.generateSubscriptionCode({'code': _u.code});
      final mc = (res['monthlyCode'] ?? '').toString();
      if (!mounted) return;
      setState(() => _u = _u.copyWith(monthlyCode: mc));
      if (mc.isNotEmpty) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('تم توليد رمز التفعيل 🔑'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('الطالب: ${_u.name}'),
                const SizedBox(height: 6),
                const Text('أرسل هذا الرمز للطالب ليدخله في خانة التفعيل:', style: TextStyle(fontSize: 12.5)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SelectableText(
                    mc,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: mc));
                  showAppToast(context, 'تم نسخ رمز التفعيل');
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('نسخ الرمز'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('تم'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _activateMonth() async {
    setState(() => _saving = true);
    try {
      final res = await AuthRepository.instance.activateSubscription({'code': _u.code});
      final mc = (res['monthlyCode'] ?? '').toString();
      if (!mounted) return;
      setState(() => _u = _u.copyWith(locked: false, subActive: true, monthlyCode: mc));
      if (mc.isNotEmpty) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('تم تفعيل الاشتراك الشهري ✅'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('الطالب: ${_u.name}'),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SelectableText(
                    mc,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: mc));
                  showAppToast(context, 'تم نسخ الرمز الشهري');
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('نسخ الرمز'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('تم'),
              ),
            ],
          ),
        );
      } else {
        showAppToast(context, 'تم التفعيل لمدة شهر ✅');
      }
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleLock() async {
    final nextLock = !_u.locked;
    try {
      await UserRepository.instance.edit({'code': _u.code, 'lock': nextLock});
      if (!mounted) return;
      setState(() => _u = _u.copyWith(locked: nextLock));
      showAppToast(
        context,
        nextLock ? AppStrings.codeLocked : 'تم تفعيل الكود لمدة شهر جديد',
      );
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _unlink() async {
    try {
      await UserRepository.instance.edit({'code': _u.code, 'unlink': true});
      if (!mounted) return;
      showAppToast(context, 'تم فك الربط');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: const Text('حذف هذا الحساب نهائياً؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AppStrings.cancel)),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(AppStrings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await UserRepository.instance.remove({'code': _u.code});
      if (!mounted) return;
      showAppToast(context, AppStrings.deleted);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final myRole = context.watch<AuthProvider>().user?.role ?? '';
    final isFull = AppConstants.isFullAdmin(myRole);
    final isStudent = _u.role == 'student';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: SubPageHeader(title: _u.name),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: c.primarySoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _u.code.toUpperCase(),
                              style: TextStyle(
                                  color: c.primary,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (_u.monthlyCode.isNotEmpty) ...[
                          StatusTag('الرمز الشهري: ${_u.monthlyCode}',
                              tone: TagTone.green),
                          const SizedBox(width: 8),
                        ],
                        if (_u.locked)
                          const StatusTag('الكود موقوف مؤقتاً',
                              tone: TagTone.red),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (!isFull) ...[
                      Text(_u.name,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      const Text('المجموعات:',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      ...widget.groups.map((g) => CheckboxListTile(
                            value: _gids.contains(g.id),
                            title: Text(g.name),
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: (v) => setState(() {
                              if (v == true) {
                                _gids.add(g.id);
                              } else {
                                _gids.remove(g.id);
                              }
                            }),
                          )),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton(
                            onPressed: _saving ? null : _saveGroupsOnly,
                            child: const Text('حفظ المجموعات'),
                          ),
                          if (AppConstants.canToggleLock(myRole))
                            OutlinedButton(
                              onPressed: _toggleLock,
                              child: Text(_u.locked
                                  ? '🔓 فتح الكود'
                                  : '🔒 إيقاف الكود مؤقتاً'),
                            ),
                        ],
                      ),
                    ] else ...[
                      TextField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                              labelText: AppStrings.name)),
                      const SizedBox(height: 8),
                      if (!isStudent) ...[
                        TextField(
                          controller: _pwCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText:
                                'كلمة مرور جديدة (اتركها فارغة للإبقاء على الحالية)',
                          ),
                        ),
                        const SizedBox(height: 8),
                      ] else ...[
                        TextField(
                            controller: _provCtrl,
                            decoration: const InputDecoration(
                                labelText: AppStrings.governorate)),
                        const SizedBox(height: 8),
                        TextField(
                            controller: _pphCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                                labelText: 'هاتف ولي الأمر')),
                        const SizedBox(height: 8),
                        TextField(
                            controller: _sphCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                                labelText: 'هاتف الطالب')),
                        const SizedBox(height: 8),
                        const Text('المجموعات (يمكن اختيار أكثر من مجموعة)',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        ...widget.groups.map((g) => CheckboxListTile(
                              value: _gids.contains(g.id),
                              title: Text(g.name),
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              onChanged: (v) => setState(() {
                                if (v == true) {
                                  _gids.add(g.id);
                                } else {
                                  _gids.remove(g.id);
                                }
                              }),
                            )),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton(
                            onPressed: _saving ? null : _saveFull,
                            child: const Text(AppStrings.save),
                          ),
                          OutlinedButton(
                            onPressed: _toggleLock,
                            child: Text(_u.locked
                                ? '🔓 فتح الكود'
                                : '🔒 قفل الكود مؤقتاً'),
                          ),
                          if (isStudent) ...[
                            ElevatedButton(
                              onPressed: _saving ? null : _activateMonth,
                              child: const Text('موافقة وتفعيل شهر'),
                            ),
                            OutlinedButton(
                              onPressed: _saving ? null : _generateCodeOnly,
                              child: const Text('توليد رمز تفعيل للطالب'),
                            ),
                            OutlinedButton(
                              onPressed: _unlink,
                              child: const Text('فك الربط (تليكرام والجهاز)'),
                            ),
                          ],
                          OutlinedButton(
                            onPressed: _delete,
                            style: OutlinedButton.styleFrom(
                                foregroundColor: c.error),
                            child: const Text(AppStrings.delete),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
