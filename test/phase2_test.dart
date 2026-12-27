import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:imtihanani/core/theme/app_theme.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/models/submission_model.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/screens/subscription/renewal.dart';
import 'package:imtihanani/services/notification_service.dart';
import 'package:imtihanani/widgets/fullscreen_viewer.dart';
import 'package:imtihanani/widgets/drawing_canvas.dart';
import 'repositories_test.dart' show FakeGateway;

class _ImageGateway extends FakeGateway {
  @override
  Future<Uint8List> getBytes(String path) async {
    calls.add(path);
    return Uint8List.fromList(kTransparentImage);
  }
}

const kTransparentImage = <int>[
  137,
  80,
  78,
  71,
  13,
  10,
  26,
  10,
  0,
  0,
  0,
  13,
  73,
  72,
  68,
  82,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  1,
  8,
  6,
  0,
  0,
  0,
  31,
  21,
  196,
  137,
  0,
  0,
  0,
  10,
  73,
  68,
  65,
  84,
  120,
  156,
  99,
  0,
  1,
  0,
  0,
  5,
  0,
  1,
  13,
  10,
  45,
  180,
  0,
  0,
  0,
  0,
  73,
  69,
  78,
  68,
  174,
  66,
  96,
  130
];
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('local Arabic typeface applies to light and dark themes', () {
    for (final mode in Brightness.values) {
      final theme = AppTheme.buildTheme(mode, null);
      expect(theme.textTheme.bodyMedium?.fontFamily, 'Cairo');
      expect(theme.textTheme.titleLarge?.fontFamily, 'Cairo');
    }
  });
  test('renewal link contains only opaque account reference', () {
    const ref = '1234567890abcdef1234567890abcdef';
    final link = Uri.parse(renewalMessage(ref).split('\n').last);
    expect(link.scheme, 'https');
    expect(link.queryParameters, {'renew': ref});
  });
  test('muting conquest is isolated per category and account', () async {
    SharedPreferences.setMockInitialValues({});
    await NotificationService.instance.setCategory('s1', [], 'conquest', false);
    expect(NotificationService.enabled('S1', 'conquest'), false);
    expect(NotificationService.enabled('s2', 'conquest'), true);
    expect(NotificationService.enabled('s1', 'raid'), true);
    await NotificationService.instance.setCategory('s1', [], 'conquest', true);
    expect(NotificationService.enabled('s1', 'conquest'), true);
  });
  testWidgets(
      'grading zoom keeps tools and does not reload paper or draw during pinch',
      (tester) async {
    final gateway = _ImageGateway();
    BaseRepository.testGatewayOverride = gateway;
    addTearDown(() => BaseRepository.testGatewayOverride = null);
    final strokes = <DrawStroke>[];
    var undo = 0;
    await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => ThemeProvider(),
        child: MaterialApp(
            home: FullscreenViewer(
                items: [ViewerPageItem(apiPath: 'img?e=1', strokes: strokes)],
                editable: true,
                initialTool: DrawTool.pen,
                onPushUndo: (s, json) => undo++))));
    for (var i = 0; i < 40 && find.byType(Image).evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(find.byType(Image), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    expect(find.textContaining('150%'), findsOneWidget);
    expect(find.byIcon(Icons.remove_rounded), findsOneWidget);
    final a = await tester.startGesture(const Offset(330, 300));
    final b = await tester.startGesture(const Offset(470, 300));
    await a.moveBy(const Offset(-55, 0));
    await b.moveBy(const Offset(55, 0));
    await tester.pump();
    await a.moveBy(const Offset(-30, 0));
    await b.moveBy(const Offset(30, 0));
    await tester.pump();
    expect(
        tester
            .widget<InteractiveViewer>(find.byType(InteractiveViewer))
            .transformationController!
            .value
            .getMaxScaleOnAxis(),
        greaterThan(1.5));
    await a.up();
    await b.up();
    await tester.pump();
    expect(strokes, isEmpty);
    expect(undo, 0);
    await tester.dragFrom(const Offset(400, 300), const Offset(55, 55));
    await tester.pump();
    expect(strokes, hasLength(1));
    expect(undo, 1);
    expect(gateway.calls, ['img?e=1']);
    await tester.tap(find.byIcon(Icons.fit_screen_rounded));
    await tester.pump();
    expect(find.textContaining('100%'), findsOneWidget);
  });
}
