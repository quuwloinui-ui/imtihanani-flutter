import 'package:integration_test/integration_test.dart';

import '../test/student_journey_test.dart' as journey;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  journey.main();
}
