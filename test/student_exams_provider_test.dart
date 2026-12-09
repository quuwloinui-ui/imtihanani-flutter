import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/providers/student_exams_provider.dart';

void main() {
  const now = 10000000;
  // مفتوح: بدأ قبل 100 ثانية ويستمر ساعة
  const open = ExamModel(id: 'open', title: 'م', start: now - 100000, mins: 60);
  const soon =
      ExamModel(id: 'soon', title: 'ق1', start: now + 1000000, mins: 60);
  const later =
      ExamModel(id: 'later', title: 'ق2', start: now + 5000000, mins: 60);
  const oldEnd = ExamModel(id: 'old', title: 'ن1', start: 1000000, mins: 1);
  const newEnd = ExamModel(id: 'new', title: 'ن2', start: 2000000, mins: 1);

  test(
      'sortForStudent: open first, then upcoming (nearest first), then ended (newest first)',
      () {
    final sorted = StudentExamsProvider.sortForStudent(
      [oldEnd, later, newEnd, open, soon],
      now,
    );
    expect(sorted.map((e) => e.id).toList(),
        ['open', 'soon', 'later', 'new', 'old']);
  });

  test('sortForStudent does not mutate the input list', () {
    final input = [oldEnd, open];
    StudentExamsProvider.sortForStudent(input, now);
    expect(input.first.id, 'old');
  });
}
