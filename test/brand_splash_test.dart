import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:imtihanani/widgets/brand_splash_screen.dart';

void main() {
  for (final mode in Brightness.values) {
    testWidgets('Splash completes once after 2450ms in $mode', (tester) async {
      var calls = 0;
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: mode),
          home: BrandSplashScreen(onCompleted: () => calls++),
        ),
      );
      for (final ms in [500, 600, 500, 849]) {
        await tester.pump(Duration(milliseconds: ms));
        expect(calls, 0);
      }
      expect(find.text('منصة امتحاناتي'), findsOneWidget);
      expect(find.text('امتحانات السادس الإعدادي'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 17));
      expect(calls, 1);
      await tester.pump(const Duration(seconds: 3));
      expect(calls, 1);
    });
  }
  testWidgets('Reduced motion completes on first frame', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: BrandSplashScreen(onCompleted: () => calls++),
        ),
      ),
    );
    expect(calls, 1);
    await tester.pumpAndSettle();
    expect(calls, 1);
  });
}
