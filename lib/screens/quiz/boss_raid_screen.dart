import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../widgets/status_tag.dart';

class BossRaidScreen extends StatefulWidget {
  const BossRaidScreen({super.key, this.initialRaidId});
  final String? initialRaidId;

  @override
  State<BossRaidScreen> createState() => _BossRaidScreenState();
}

class _BossRaidScreenState extends State<BossRaidScreen> {
  Map<String, dynamic>? _raid;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  int _qIdx = 0;
  int _request = 0;
  final _writtenCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load(id: widget.initialRaidId);
  }

  @override
  void dispose() {
    _writtenCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({String? id}) async {
    if (_busy) return;
    final token = ++_request;
    if (_raid == null) setState(() => _loading = true);
    try {
      final res = await QuizRepository.instance.activeRaids(id: id);
      if (!mounted || _busy || token != _request) return;
      setState(() {
        if (_raid?['id'] != res['raid']?['id']) {
          _qIdx = 0;
          _writtenCtrl.clear();
        }
        _raid = res['raid'] as Map<String, dynamic>?;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || token != _request) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _attack(String questionId, dynamic answer) async {
    final r = _raid;
    if (r == null || _busy) return;
    if (answer is String && answer.trim().isEmpty) {
      showAppToast(context, 'اكتب إجابتك أولاً');
      return;
    }
    ++_request;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.attackRaid(
        r['id'].toString(),
        questionId,
        answer,
      );
      if (!mounted) return;
      _writtenCtrl.clear();
      final qs = (res['raid']?['questions'] as List?) ?? const [];
      setState(() {
        _raid = res['raid'] as Map<String, dynamic>? ?? _raid;
        _busy = false;
        if (qs.isNotEmpty && res['correct'] != true && res['half'] != true) {
          _qIdx++;
        }
      });
      final dmg = res['damage'] ?? 0;
      final ok = res['correct'] == true;
      showAppToast(
        context,
        ok
            ? 'ضربة ناجحة! -$dmg طاقة للزعيم (Combo x${res['multiplier'] ?? 1})'
            : 'أخطأت! انكسر الـ Combo',
        isError: !ok,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _openCreateDialog() async {
    const subjects = [
      'الفيزياء',
      'الكيمياء',
      'الأحياء',
      'الرياضيات',
      'اللغة العربية',
      'اللغة الإنكليزية',
      'شامل وزاري',
    ];
    String subj = subjects[0];
    final chCtrl = TextEditingController(text: 'الفصل الأول');
    final hpCtrl = TextEditingController(text: '5000');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إطلاق غارة فصل جديدة'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: subj,
                  decoration: const InputDecoration(labelText: 'المادة'),
                  items: subjects
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => subj = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: chCtrl,
                  decoration: const InputDecoration(labelText: 'اسم الفصل'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hpCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'طاقة الزعيم (HP)',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('إطلاق الغارة'),
              ),
            ],
          ),
        ),
      ),
    );
    final chapter = chCtrl.text.trim();
    final hp = int.tryParse(hpCtrl.text.trim()) ?? 5000;
    Future.delayed(const Duration(milliseconds: 400), () {
      chCtrl.dispose();
      hpCtrl.dispose();
    });
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.createRaid({
        'subject': subj,
        'chapter': chapter.isNotEmpty ? chapter : 'الفصل الأول',
        'bossMaxHp': hp.clamp(300, 1000000),
        'scope': 'iraq',
        'durationMins': 30,
      });
      if (!mounted) return;
      setState(() {
        _raid = res['raid'] as Map<String, dynamic>?;
        _busy = false;
      });
      showAppToast(context, 'تم إطلاق غارة الفصل بنجاح!');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watch<ThemeProvider>().colors(context);
    final role = context.watch<AuthProvider>().user?.role ?? 'student';
    final isManager = AppConstants.isManager(role);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.bg,
          elevation: 0,
          title: Text(
            'غارات الفصول (إسقاط الزعيم)',
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 16.5,
            ),
          ),
          iconTheme: IconThemeData(color: colors.text),
          actions: [
            if (isManager)
              IconButton(
                tooltip: 'إطلاق غارة جديدة',
                icon: const Icon(Icons.add_circle_outline_rounded),
                onPressed: _openCreateDialog,
              ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => _load(id: _raid?['id']?.toString()),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _raid == null
            ? Center(
                child: Text(_error!, style: TextStyle(color: colors.muted)),
              )
            : _raid == null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 48,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'لا توجد غارة نشطة حالياً',
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    if (isManager) ...[
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _openCreateDialog,
                        child: const Text('إطلاق غارة فصل الآن'),
                      ),
                    ],
                  ],
                ),
              )
            : _buildBody(colors),
      ),
    );
  }

  Widget _buildBody(AppThemeColors colors) {
    final r = _raid!;
    final hp = (r['bossHp'] as num?)?.toInt() ?? 0;
    final maxHp = ((r['bossMaxHp'] as num?)?.toInt() ?? 5000).clamp(1, 9999999);
    final ratio = (hp / maxHp).clamp(0.0, 1.0);
    final status = (r['status'] ?? 'active').toString();
    final qs =
        (r['questions'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        const [];
    final remaining = qs.where((q) => q['solved'] != true).toList();
    final curQ = remaining.isNotEmpty
        ? remaining[_qIdx % remaining.length]
        : null;
    final top =
        (r['topAttackers'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        const [];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: status == 'defeated' ? colors.success : colors.danger,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (r['title'] ?? '').toString(),
                style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${r['subject']} · ${r['chapter']}',
                style: TextStyle(color: colors.primary, fontSize: 13),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 4,
                spacing: 8,
                children: [
                  Text(
                    'طاقة الزعيم (HP)',
                    style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  Text(
                    '$hp / $maxHp',
                    style: TextStyle(
                      color: status == 'defeated'
                          ? colors.success
                          : colors.danger,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 12,
                  backgroundColor: colors.bg,
                  color: status == 'defeated' ? colors.success : colors.danger,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                status == 'defeated'
                    ? 'تم إسقاط الزعيم وتحرير الفصل بالكامل!'
                    : 'ضررك الإجمالي: ${r['myDamage'] ?? 0} · Combo الحالي: ${r['myCombo'] ?? 0}',
                style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (status == 'active' && qs.isNotEmpty && remaining.isEmpty)
          const Text('أكملت أسئلة الغارة. تابِع تقدّم فريقك من زر التحديث.'),
        if (status == 'active' && curQ != null) ...[
          Text(
            'المتبقي ${remaining.length} من ${qs.length} • ${r['subject'] ?? ''}',
          ),
          LinearProgressIndicator(
            value: (qs.length - remaining.length) / qs.length,
          ),
          const SizedBox(height: 8),
          _buildQuestionCard(colors, curQ),
        ],
        if (top.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'أقوى المهاجمين',
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 8),
                ...top.map(
                  (a) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${a['name']} (${a['prov']})',
                            style: TextStyle(color: colors.text, fontSize: 13),
                          ),
                        ),
                        Text(
                          '${a['damage']} ضرر',
                          style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuestionCard(AppThemeColors colors, Map<String, dynamic> q) {
    final qid = q['id'].toString();
    final type = (q['type'] ?? 'mcq').toString();
    final opts =
        (q['opts'] as List?)?.map((e) => e.toString()).toList() ?? const [];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (q['t'] ?? '').toString(),
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 10),
          if (type == 'written' || type == 'fill') ...[
            TextField(
              controller: _writtenCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'اكتب الإجابة هنا للهجوم...',
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _busy
                  ? null
                  : () => _attack(qid, _writtenCtrl.text.trim()),
              child: const Text('توجيه الضربة'),
            ),
          ] else
            ...List.generate(opts.length, (i) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ElevatedButton(
                  onPressed: _busy ? null : () => _attack(qid, i),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 44),
                  ),
                  child: Text(opts[i]),
                ),
              );
            }),
        ],
      ),
    );
  }
}
