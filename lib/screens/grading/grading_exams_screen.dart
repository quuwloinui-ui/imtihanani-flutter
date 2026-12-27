import 'dart:async' show unawaited;
import '../../core/navigation/app_nav.dart';
import '../../repositories/exam_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../models/exam_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_tag.dart';
import 'grading_list_screen.dart';

class GradingExamsScreen extends StatefulWidget {
  const GradingExamsScreen({super.key});

  @override
  State<GradingExamsScreen> createState() => _GradingExamsScreenState();
}

class _GradingExamsScreenState extends State<GradingExamsScreen> {
  bool _loading = true;
  String? _error;
  List<ExamModel> _exams = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ExamRepository.instance.examsRaw(fresh: true);
      if (!mounted) return;
      if (res['now'] is num) {
        context
            .read<AuthProvider>()
            .updateServerTime((res['now'] as num).toInt());
      }
      final list = ((res['exams'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => ExamModel.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => b.start.compareTo(a.start));
      setState(() {
        _exams = list;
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
    final nowMs = context.watch<AuthProvider>().nowMs();

    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: TextStyle(color: c.error)),
            const SizedBox(height: 8),
            ElevatedButton(
                onPressed: _load, child: const Text('إعادة المحاولة')),
          ],
        ),
      );
    }

    if (_exams.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text('لا توجد امتحانات',
                      style: TextStyle(color: c.muted)),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        itemCount: _exams.length,
        itemBuilder: (context, i) {
          final e = _exams[i];
          return Card(
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              title: Text(e.title,
                  style: TextStyle(fontWeight: FontWeight.w600, color: c.text)),
              subtitle: Text(Formatters.formatDateTime(e.start),
                  style: TextStyle(color: c.muted, fontSize: 12.5)),
              trailing: examStatusTag(e.statusAt(nowMs)),
              onTap: () async {
                await AppNav.push(context, GradingListScreen(exam: e));
                if (mounted) unawaited(_load());
              },
            ),
          );
        },
      ),
    );
  }
}
