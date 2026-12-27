import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/theme_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../widgets/app_header.dart';
import '../../widgets/status_tag.dart';
import 'self_test_controller.dart';
import 'widgets/self_test_views.dart';

class SelfTestScreen extends StatefulWidget {
  final QuizRepository? repository;
  const SelfTestScreen({super.key, this.repository});

  @override
  State<SelfTestScreen> createState() => _SelfTestScreenState();
}

class _SelfTestScreenState extends State<SelfTestScreen> {
  final TextEditingController _writtenCtrl = TextEditingController();
  late final SelfTestController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = SelfTestController(
      repository: widget.repository,
      onError: (msg) {
        if (mounted) showAppToast(context, msg, isError: true);
      },
      onVoiceAppend: (words) {
        if (!mounted) return;
        final cur = _writtenCtrl.text.trim();
        _writtenCtrl.text = cur.isEmpty ? words : '$cur $words';
      },
    )..init();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _writtenCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListenableBuilder(
        listenable: _ctrl,
        builder: (context, _) {
          final subjects = _ctrl.groupedSubjects;
          return Scaffold(
            appBar: SubPageHeader(
              title: _ctrl.selectedSubject == null
                  ? '🧪 اختبر نفسك بالمادة'
                  : '🧪 ${_ctrl.selectedSubject} (${_ctrl.totalPoints} نقطة)',
            ),
            body: _ctrl.loading
                ? const Center(child: CircularProgressIndicator())
                : _ctrl.selectedSubject == null
                    ? SelfTestSubjectListView(
                        colors: c,
                        subjects: subjects,
                        onSelectSubject: (name) {
                          _writtenCtrl.clear();
                          _ctrl.selectSubject(name);
                        },
                      )
                    : SelfTestPracticeView(
                        colors: c,
                        controller: _ctrl,
                        allSubjectQs: subjects[_ctrl.selectedSubject!] ?? [],
                        writtenCtrl: _writtenCtrl,
                        onNextOrRestart: (len) {
                          _writtenCtrl.clear();
                          _ctrl.nextOrRestart(len);
                        },
                      ),
          );
        },
      ),
    );
  }
}
