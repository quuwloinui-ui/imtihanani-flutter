import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/services/notification_service.dart';
import 'package:imtihanani/services/notifications/notification_route_parser.dart';

void main() {
  group('NotificationRouteParser', () {
    test('routes chat notifications and trims room identifiers', () {
      expect(
        NotificationRouteParser.parse({'type': 'chat', 'room': ' news '}),
        {'screen': 'chat', 'room': 'news'},
      );
    });

    test('routes grade and exam notifications with examId', () {
      expect(
        NotificationRouteParser.parse({'type': 'grade', 'examId': 'ex_42'}),
        {'screen': 'grade', 'examId': 'ex_42'},
      );
      expect(
        NotificationRouteParser.parse({'type': 'exam', 'examId': 'ex_99'}),
        {'screen': 'exam', 'examId': 'ex_99'},
      );
    });

    test('routes tournament and conquest notifications', () {
      expect(
        NotificationRouteParser.parse({
          'type': 'tournament',
          'tournamentId': ' cup_7 ',
        }),
        {'screen': 'tournament', 'tournamentId': 'cup_7'},
      );
      expect(
        NotificationRouteParser.parse({'type': 'conquest'}),
        {'screen': 'conquest'},
      );
    });

    test('normalizes non-string payload values without throwing', () {
      expect(
        NotificationRouteParser.parse({'type': 'chat', 'room': 42}),
        {'screen': 'chat', 'room': '42'},
      );
      expect(
        NotificationRouteParser.parse({'type': 'exam', 'examId': null}),
        {'screen': 'exam', 'examId': ''},
      );
    });

    test('returns null for missing, blank, or unsupported types', () {
      expect(NotificationRouteParser.parse({}), isNull);
      expect(NotificationRouteParser.parse({'type': '  '}), isNull);
      expect(NotificationRouteParser.parse({'type': 'unknown'}), isNull);
    });
  });

  group('NotificationService compatibility', () {
    test('keeps the existing routeFromData API behavior', () {
      expect(
        NotificationService.routeFromData({'type': 'chat', 'room': 'news'}),
        {'screen': 'chat', 'room': 'news'},
      );
      expect(NotificationService.routeFromData({'type': 'unknown'}), isNull);
    });
  });
}
