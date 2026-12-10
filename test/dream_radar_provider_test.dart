import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/models/submission_model.dart';
import 'package:imtihanani/providers/dream_radar_provider.dart';

void main() {
  test('matchSubject detects Iraqi 6th Preparatory subjects accurately', () {
    expect(DreamRadarProvider.matchSubject('امتحان فيزياء الفصل الأول'),
        'الفيزياء');
    expect(DreamRadarProvider.matchSubject('الكيمياء - الثرموداينمك'),
        'الكيمياء');
    expect(DreamRadarProvider.matchSubject('التربية الإسلامية'),
        'التربية الإسلامية');
    expect(DreamRadarProvider.matchSubject('امتحان شامل'), isNull);
  });

  test('syncFromExams computes predicted average and diagnostics', () {
    final radar = DreamRadarProvider();
    const exams = [
      ExamModel(
        id: 'e1',
        title: 'فيزياء',
        start: 1000,
        mins: 60,
        qs: [ExamQuestion(n: '1', max: 30)],
      ),
      ExamModel(
        id: 'e2',
        title: 'كيمياء',
        start: 2000,
        mins: 60,
        qs: [ExamQuestion(n: '1', max: 100)],
      ),
    ];
    final mine = {
      'e1': const SubmissionModel(exam: 'e1', graded: true, total: 30),
      'e2': const SubmissionModel(exam: 'e2', graded: true, total: 70),
    };

    radar.syncFromExams(exams, mine);

    expect(radar.realGradedSubjectCount, 2);
    expect(radar.lostMarksDiagnostics.first.subject, 'الكيمياء');
    expect(radar.weeklyTasks.isNotEmpty, true);
  });
}
