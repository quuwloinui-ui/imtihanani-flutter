/// Converts notification payload data into a navigation instruction.
///
/// This class deliberately has no Firebase, Flutter navigation, or storage
/// dependencies so payload handling can be tested independently.
class NotificationRouteParser {
  const NotificationRouteParser._();

  /// Returns the destination and its parameters, or `null` for unsupported
  /// notification types.
  static Map<String, String>? parse(Map<String, dynamic> data) {
    final type = (data['type'] ?? '').toString().trim();

    switch (type) {
      case 'chat':
        return <String, String>{
          'screen': 'chat',
          'room': (data['room'] ?? '').toString().trim(),
        };
      case 'grade':
      case 'exam':
        return <String, String>{
          'screen': type,
          'examId': (data['examId'] ?? '').toString().trim(),
        };
      case 'tournament':
        return <String, String>{
          'screen': 'tournament',
          'tournamentId': (data['tournamentId'] ?? '').toString().trim(),
        };
      case 'conquest':
        return <String, String>{'screen': 'conquest'};
      default:
        return null;
    }
  }
}
