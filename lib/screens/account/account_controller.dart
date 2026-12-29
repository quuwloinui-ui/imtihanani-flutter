import 'package:material_ui/material_ui.dart';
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

  int _loadRevision = 0;

  Future<void> loadStudentAccount({BuildContext? context}) async {
    final owner = auth.user?.code;
    final revision = ++_loadRevision;
    bool current() =>
        !_disposed && auth.user?.code == owner && revision == _loadRevision;
    loading = true;
    _notify();
    try {
      await auth.refreshUser();
      if (!current()) return;
      if (!(auth.user?.isSubscriptionActive ?? false)) {
        loading = false;
        _notify();
        return;
      }
      final res = await ExamRepository.instance.studentOverview(
        combined: auth.user?.examOverview == true,
        averages: true,
      );
      if (!current()) return;
      if (res['now'] is num) {
        auth.updateServerTime((res['now'] as num).toInt());
      }
      final loadedExams = ((res['exams'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => ExamModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final subs = ((res['subs'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => SubmissionModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final avgMap = <String, double>{};
      final avgRaw = res['avg'];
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
      if (!current()) return;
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
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            title: const Text('طلبات المصادقة والاشتراك'),
            content: SizedBox(
              width: 440,
              child: list.isEmpty
                  ? const Text('لا توجد طلبات مصادقة حالياً')
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const Divider(height: 14),
                      itemBuilder: (_, i) {
                        final r = list[i];
                        final st = (r['status'] ?? 'pending').toString();
                        final name = (r['fullName'] ?? r['name'] ?? '').toString();
                        final info = [
                          'الكود: ${r['code']}',
                          if ((r['monthlyCode'] ?? '').toString().isNotEmpty)
                            'الرمز: ${r['monthlyCode']}',
                        ].join(' · ');
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name.isEmpty ? 'طالب' : name,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                if (st == 'approved')
                                  const StatusTag('مقبول ✅', tone: TagTone.green)
                                else if (st == 'rejected')
                                  const StatusTag('مرفوض ❌', tone: TagTone.red)
                                else
                                  const StatusTag('قيد الانتظار', tone: TagTone.orange),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(info, style: const TextStyle(fontSize: 12)),
                            if (st != 'approved' && st != 'rejected') ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () async {
                                        try {
                                          await AuthRepository.instance.activateSubscription({
                                            'code': r['code'],
                                            'requestId': r['id'],
                                          });
                                          setDlgState(() => r['status'] = 'approved');
                                          if (context.mounted) {
                                            showAppToast(context, 'تمت الموافقة وتفعيل الطالب لمدة شهر ✅');
                                          }
                                        } catch (e) {
                                          if (context.mounted) {
                                            showAppToast(context, e.toString(), isError: true);
                                          }
                                        }
                                      },
                                      icon: const Icon(Icons.check_circle_outline, size: 18),
                                      label: const Text('موافقة'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () async {
                                        try {
                                          await AuthRepository.instance.rejectSubscriptionRequest({
                                            'code': r['code'],
                                            'requestId': r['id'],
                                          });
                                          setDlgState(() => r['status'] = 'rejected');
                                          if (context.mounted) {
                                            showAppToast(context, 'تم رفض الطلب ❌');
                                          }
                                        } catch (e) {
                                          if (context.mounted) {
                                            showAppToast(context, e.toString(), isError: true);
                                          }
                                        }
                                      },
                                      icon: const Icon(Icons.cancel_outlined, size: 18, color: Colors.redAccent),
                                      label: const Text('رفض', style: TextStyle(color: Colors.redAccent)),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> logout(BuildContext context) async {
    final theme = context.read<ThemeProvider>();
    final chat = context.read<ChatProvider>();
    final uploads = context.read<UploadQueueProvider>();
    chat.clear();
    uploads.clear();
    await auth.logout(theme);
  }

  Future<void> deleteAccount(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الحساب نهائياً'),
        content: const Text(
          'سيتم حذف حسابك وبياناتك نهائياً ولا يمكن التراجع. هل أنت متأكد؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final theme = context.read<ThemeProvider>();
    final chat = context.read<ChatProvider>();
    final uploads = context.read<UploadQueueProvider>();
    try {
      await auth.deleteAccount(theme);
      chat.clear();
      uploads.clear();
    } catch (e) {
      if (context.mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    wipeCodeCtrl.dispose();
    wipePwCtrl.dispose();
    super.dispose();
  }
}
