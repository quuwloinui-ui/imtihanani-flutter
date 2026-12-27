import '../../core/l10n/app_strings.dart';
import '../../repositories/grading_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../models/stats_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_tag.dart';

class MonthlyRankingScreen extends StatefulWidget {
  const MonthlyRankingScreen({super.key});

  @override
  State<MonthlyRankingScreen> createState() => _MonthlyRankingScreenState();
}

class _MonthlyRankingScreenState extends State<MonthlyRankingScreen> {
  late TextEditingController _monthCtrl;
  bool _loading = false;
  String? _error;
  MonthlyRankResult? _result;

  @override
  void initState() {
    super.initState();
    final nowMs = context.read<AuthProvider>().nowMs() + 3 * 3600000;
    final dt = DateTime.fromMillisecondsSinceEpoch(nowMs, isUtc: true);
    _monthCtrl = TextEditingController(
      text: '${dt.year}-${dt.month.toString().padLeft(2, '0')}',
    );
  }

  @override
  void dispose() {
    _monthCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    final m = _monthCtrl.text.trim();
    if (m.isEmpty) {
      showAppToast(context, 'اختر الشهر', isError: true);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await GradingRepository.instance.monthly(m);
      if (!mounted) return;
      setState(() {
        _result = MonthlyRankResult.fromJson(res);
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final r = _result;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الشهر (YYYY-MM)',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: TextField(
                    controller: _monthCtrl,
                    decoration: const InputDecoration(hintText: '2026-12'),
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                    onPressed: _fetch, child: const Text('عرض الترتيب')),
              ],
            ),
          ),
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_error!, style: TextStyle(color: c.error)),
            ),
          )
        else if (r != null) ...[
          if (r.exams.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Center(
                  child: Text('لا توجد امتحانات في هذا الشهر.',
                      style: TextStyle(color: c.muted)),
                ),
              ),
            )
          else if (r.rows.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Center(
                  child: Text('لا توجد درجات مصحّحة لهذا الشهر بعد.',
                      style: TextStyle(color: c.muted)),
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'يعرض أعلى ${r.rows.length}${r.candidates > r.rows.length ? " من ${r.candidates}" : ""} طالباً، مرتبين من الأعلى إلى الأقل حسب النسبة المئوية لمجموع درجات امتحانات الشهر.',
                      style: TextStyle(color: c.muted, fontSize: 12.5),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: [
                          const DataColumn(label: Text('#')),
                          const DataColumn(label: Text(AppStrings.name)),
                          ...r.exams.map((e) => DataColumn(
                              label: Text(
                                  '${e.title} (/${Formatters.formatNum(e.max)})'))),
                          const DataColumn(label: Text('المجموع')),
                          const DataColumn(label: Text('%')),
                        ],
                        rows: r.rows
                            .map((x) => DataRow(cells: [
                                  DataCell(StatusTag('${x.rank}',
                                      tone: x.rank <= 3
                                          ? TagTone.orange
                                          : TagTone.primary)),
                                  DataCell(Text(x.name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700))),
                                  for (int i = 0; i < r.exams.length; i++)
                                    DataCell(Text(
                                        i < x.sc.length && x.sc[i] != null
                                            ? Formatters.formatNum(x.sc[i])
                                            : '—')),
                                  DataCell(Text(
                                    '${Formatters.formatNum(x.total)} / ${Formatters.formatNum(x.max)}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  )),
                                  DataCell(Text('${x.pct}%')),
                                ]))
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}
