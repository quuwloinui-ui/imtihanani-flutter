import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/services/notification_service.dart';

void main() {
  group('NotificationService.routeFromData', () {
    test('routes chat notifications with room id', () {
      final route = NotificationService.routeFromData({
        'type': 'chat',
        'room': 'news',
      });
      expect(route, {'screen': 'chat', 'room': 'news'});
    });

    test('routes grade and exam notifications with examId', () {
      expect(
        NotificationService.routeFromData({
          'type': 'grade',
          'examId': 'ex_42',
        }),
        {'screen': 'grade', 'examId': 'ex_42'},
      );
      expect(
        NotificationService.routeFromData({
          'type': 'exam',
          'examId': 'ex_99',
        }),
        {'screen': 'exam', 'examId': 'ex_99'},
      );
    });

    test('returns null for unknown or empty payload type', () {
      expect(NotificationService.routeFromData({}), isNull);
      expect(NotificationService.routeFromData({'type': 'unknown'}), isNull);
    });
  });
}
