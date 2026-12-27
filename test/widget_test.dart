import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/widgets/score_ring.dart';
import 'package:imtihanani/widgets/status_tag.dart';
import 'package:provider/provider.dart';

Widget _host(Widget child) {
  return ChangeNotifierProvider<ThemeProvider>(
    create: (_) => ThemeProvider(),
    child: MaterialApp(
      locale: const Locale('ar'),
      builder: (context, w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  testWidgets('StatusTag يعرض النص المُمرَّر', (tester) async {
    await tester
        .pumpWidget(_host(const StatusTag('مفتوح الآن', tone: TagTone.green)));
    expect(find.text('مفتوح الآن'), findsOneWidget);
  });

  testWidgets('ScoreRing يحسب النسبة المئوية ويعرضها', (tester) async {
    await tester.pumpWidget(_host(const ScoreRing(value: 8, max: 10)));
    await tester.pumpAndSettle();
    expect(find.text('80%'), findsOneWidget);
  });

  testWidgets('ScoreRing لا ينهار عند max = 0', (tester) async {
    await tester.pumpWidget(_host(const ScoreRing(value: 5, max: 0)));
    await tester.pumpAndSettle();
    expect(find.text('0%'), findsOneWidget);
  });

  testWidgets('examStatusTag يُظهر الحالة الصحيحة لكل مرحلة', (tester) async {
    await tester.pumpWidget(_host(Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        examStatusTag(ExamStatus.up),
        examStatusTag(ExamStatus.open),
        examStatusTag(ExamStatus.end),
      ],
    )));
    expect(find.text('قادم'), findsOneWidget);
    expect(find.text('مفتوح الآن'), findsOneWidget);
    expect(find.text('منتهي'), findsOneWidget);
  });
}
