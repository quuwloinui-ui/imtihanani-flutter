import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/exam_model.dart';
import '../../models/submission_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/upload_queue_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/exam_repository.dart';
import '../../widgets/status_tag.dart';

class AccountController extends ChangeNotifier {
  AccountController(this.auth);

  final AuthProvider auth;
  bool loading = false;
  bool wiping = false;
  String wipeStatus = '';
  List<ExamModel> exams = [];
  Map<String, SubmissionModel> mine = {};
  Map<String, double> averages = {};
  final wipeCodeCtrl = TextEditingController();
  final wipePwCtrl = TextEditingController();

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool get isStudent => auth.user?.role == 'student';
  bool get isFullAdmin => AppConstants.isFullAdmin(auth.user?.role ?? '');

  Future<void> loadStudentAccount({BuildContext? context}) async {
    loading = true;
    _notify();
    try {
      await auth.refreshUser();
      if (_disposed) return;
      if (!(auth.user?.isSubscriptionActive ?? false)) {
        loading = false;
        _notify();
        return;
      }
      final res = await Future.wait([
        ExamRepository.instance.examsRaw(),
        ExamRepository.instance.mySubmissionsRaw(),
      ]);
      if (_disposed) return;
      if (res[0]['now'] is num) {
        auth.updateServerTime((res[0]['now'] as num).toInt());
      }
      final loadedExams = ((res[0]['exams'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => ExamModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final subs = ((res[1]['subs'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => SubmissionModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final avgMap = <String, double>{};
      final avgRaw = res[1]['avg'];
      if (avgRaw is Map) {
        avgRaw.forEach((k, v) {
          if (v is num) avgMap[k.toString()] = v.toDouble();
        });
      }
      exams = loadedExams;
      mine = {for (final s in subs) s.exam: s};
      averages = avgMap;
      loading = false;
      _notify();
    } catch (e) {
      loading = false;
      _notify();
      if (!_disposed && context != null && context.mounted) {
        showAppToast(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> wipePlatform(BuildContext context) async {
    final code = wipeCodeCtrl.text.trim();
    final pw = wipePwCtrl.text;
    if (code.isEmpty || pw.isEmpty) {
      showAppToast(context, 'أدخل الكود وكلمة المرور', isError: true);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تنظيف المنصة'),
        content: const Text(
            'سيتم حذف جميع الامتحانات والطلاب نهائياً. هل أنت متأكد؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AppStrings.cancel)),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('مسح')),
        ],
      ),
    );
    if (ok != true) return;
    wiping = true;
    wipeStatus = '';
    _notify();
    const stepNames = {
      'usr': AppStrings.students,
      'sub': 'التسليمات',
      'pgi': 'صور الصفحات',
      'img': 'الصور',
      'obj': 'الاعتراضات',
      'exm': AppStrings.exams,
      'rem': 'التذكيرات',
      'grp': AppStrings.groups
    };
    var total = 0;
    try {
      for (var i = 0; i < 400; i++) {
        final j =
            await AuthRepository.instance.wipeAccount({'code': code, 'pw': pw});
        total += (j['n'] as num?)?.toInt() ?? 0;
        wipeStatus =
            'جارٍ الحذف… $total سجل — المرحلة: ${stepNames[j['step']] ?? j['step']}';
        _notify();
        if (j['done'] == true) {
          wipeStatus = 'تم التنظيف. حُذف $total سجل.';
          _notify();
          if (context.mounted) showAppToast(context, 'تم تنظيف المنصة');
          break;
        }
      }
      wipePwCtrl.clear();
    } catch (e) {
      wipeStatus = e.toString();
      _notify();
      if (context.mounted) showAppToast(context, e.toString(), isError: true);
    }
    wiping = false;
    _notify();
  }

  Future<void> showSubscriptionRequests(BuildContext context) async {
    try {
      final res = await AuthRepository.instance.subscriptionRequests();
      if (!context.mounted) return;
      final list = ((res['requests'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
                title: const Text('طلبات تفعيل الاشتراك'),
                content: SizedBox(
                    width: 420,
                    child: list.isEmpty
                        ? const Text('لا توجد طلبات حالياً')
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: list.length,
                            itemBuilder: (_, i) {
                              final r = list[i];
                              final ok = r['status'] == 'approved';
                              final info = [
                                'الكود: ${r['code']}',
                                if ((r['monthlyCode'] ?? '').toString().isNotEmpty)
                                  'الرمز الشهري: ${r['monthlyCode']}',
                              ].join(' · ');
                              return ListTile(
                                  title: Text(
                                      (r['fullName'] ?? r['name'] ?? '')
                                          .toString(),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700)),
                                  subtitle: Text(info,
                                      style: const TextStyle(fontSize: 12)),
                                  trailing: ok
                                      ? const StatusTag('مفعّل',
                                          tone: TagTone.green)
                                      : ElevatedButton(
                                          onPressed: () async {
                                            final actRes = await AuthRepository
                                                .instance
                                                .activateSubscription({
                                              'code': r['code'],
                                              'requestId': r['id']
                                            });
                                            final mc = (actRes['monthlyCode'] ?? '').toString();
                                            if (ctx.mounted) Navigator.pop(ctx);
                                            if (context.mounted) {
                                              showAppToast(
                                                  context,
                                                  mc.isNotEmpty
                                                      ? 'تم تفعيل الطالب لمدة شهر ✅ · الرمز: $mc'
                                                      : 'تم تفعيل الطالب لمدة شهر ✅');
                                            }
                                          },
                                          child: const Text('تفعيل شهر')));
                            },
                          )),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('إغلاق'))
                ],
              ));
    } catch (e) {
      if (context.mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> deleteAccount(BuildContext context) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('حذف الحساب نهائياً'),
                content: const Text(
                    'سيتم حذف حسابك وجميع بياناتك الشخصية واشتراكك وقائمة أصدقائك نهائياً ولا يمكن التراجع عن هذا الإجراء.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('إلغاء')),
                  ElevatedButton(
                      style:
                          ElevatedButton.styleFrom(backgroundColor: Colors.red),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('حذف نهائي'))
                ]));
    if (ok != true || !context.mounted) return;
    try {
      context.read<ChatProvider>().clear();
      context.read<UploadQueueProvider>().clear();
      await auth.deleteAccount(context.read<ThemeProvider>());
    } catch (e) {
      if (context.mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> logout(BuildContext context) async {
    context.read<ChatProvider>().clear();
    context.read<UploadQueueProvider>().clear();
    await auth.logout(context.read<ThemeProvider>());
  }

  @override
  void dispose() {
    _disposed = true;
    wipeCodeCtrl.dispose();
    wipePwCtrl.dispose();
    super.dispose();
  }
}
