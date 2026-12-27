import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_nav.dart';
import '../../core/storage/prefs_storage.dart';
import '../../core/utils/app_log.dart';
import '../../models/exam_model.dart';
import '../../repositories/exam_repository.dart';
import '../../screens/chat/chat_screen.dart';
import '../../screens/quiz/conquest_map_screen.dart';
import '../../screens/quiz/tournament_bracket_screen.dart';
import '../../screens/student/student_exam_detail_screen.dart';
import '../../screens/student/student_exams_screen.dart';

/// Converts parsed notification destinations into application navigation.
class NotificationNavigationHandler {
  NavigatorState? get navigator => AppNav.navigatorKey.currentState;

  Future<void> open(Map<String, String> route) async {
    final nav = navigator;
    if (nav == null) return;

    final screen = route['screen'];
    if (screen == 'conquest') {
      await nav.push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'ConquestMapScreen'),
        builder: (_) => const ConquestMapScreen(),
      ));
      return;
    }
    if (screen == 'tournament') {
      final tournamentId = route['tournamentId'] ?? '';
      await nav.push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'TournamentBracketScreen'),
        builder: (_) => TournamentBracketScreen(
          initialTournamentId: tournamentId.isNotEmpty ? tournamentId : null,
        ),
      ));
      return;
    }
    if (screen == 'chat') {
      final room = route['room'] ?? '';
      await nav.push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'ChatScreen'),
        builder: (_) => ChatScreen(
          initialRoomId: room.isNotEmpty ? room : null,
        ),
      ));
      return;
    }
    if (screen != 'grade' && screen != 'exam') return;

    final examId = route['examId'] ?? '';
    if (screen == 'grade' && examId.isNotEmpty) {
      await PrefsStorage.setString('ntf_graded_$examId', '1');
    }

    ExamModel? match;
    if (examId.isNotEmpty) {
      try {
        var result = await ExamRepository.instance.getExams();
        match = _findExam(result.exams, examId);
        if (match == null) {
          result = await ExamRepository.instance.getExams(forceRefresh: true);
          match = _findExam(result.exams, examId);
        }
      } catch (error, stackTrace) {
        AppLog.error('notification_navigation.open_exam', error, stackTrace);
      }
    }

    final currentNavigator = navigator;
    if (currentNavigator == null) return;
    if (match != null) {
      final targetExam = match;
      await currentNavigator.push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'StudentExamDetailScreen'),
        builder: (_) => StudentExamDetailScreen(exam: targetExam),
      ));
    } else {
      await currentNavigator.push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'StudentExamsScreen'),
        builder: (_) => const StudentExamsScreen(),
      ));
    }
  }

  ExamModel? _findExam(Iterable<ExamModel> exams, String examId) {
    for (final exam in exams) {
      if (exam.id == examId) return exam;
    }
    return null;
  }
}
