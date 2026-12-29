import 'package:flutter/widgets.dart';

bool get appInForeground {
  final state = WidgetsBinding.instance.lifecycleState;
  return state == null || state == AppLifecycleState.resumed;
}

// Only gate periodic UI refreshes. Exam deadlines and live answers still use
// server time, and the study clock is independent of route visibility.
bool pageInForeground(BuildContext context) =>
    appInForeground &&
    ModalRoute.isCurrentOf(context) == true &&
    TickerMode.valuesOf(context).enabled;
