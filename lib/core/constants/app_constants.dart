import '../l10n/app_strings.dart';
import 'package:material_ui/material_ui.dart';

class AppConstants {
  static const Map<String, String> roleLabels = {
    'student': 'طالب',
    'grader': AppStrings.roleGrader,
    'assistant': AppStrings.roleAssistant,
    'deputy': AppStrings.roleDeputy,
    'group_admin': 'مسؤول المجموعة',
    'teacher': AppStrings.roleGroupTeacher,
    'admin': 'المدير',
    'owner': 'المالك',
  };

  static const List<Color> defaultInkColors = [
    Color(0xFFE11D48), // أحمر
    Color(0xFF2563EB), // أزرق
    Color(0xFF16A34A), // أخضر
    Color(0xFF111827), // أسود
  ];

  static const List<String> defaultInkNames = [
    'أحمر',
    'أزرق',
    'أخضر',
    'أسود',
  ];

  static const List<String> quickPhrasesDefault = [
    'أحسنت 👏',
    'إجابة ممتازة',
    'راجع الفقرة المشار إليها',
    'الخط غير واضح',
    'خطوات الحل ناقصة',
    'انتبه للإملاء',
    'وضّح فكرتك أكثر',
    'أداء جيد ويحتاج مراجعة بسيطة',
  ];

  static const String adminTelegramHandle = 'Mostfai0';

  static const List<String> iraqiGovernorates = [
    'بغداد',
    'نينوى',
    'البصرة',
    'أربيل',
    'السليمانية',
    'دهوك',
    'كركوك',
    'الأنبار',
    'بابل',
    'كربلاء',
    'النجف',
    'ذي قار',
    'ميسان',
    'واسط',
    'ديالى',
    'صلاح الدين',
    'القادسية',
    'المثنى',
  ];

  static const List<String> iraqi6thSubjects = [
    'التربية الإسلامية',
    'اللغة العربية',
    'اللغة الإنكليزية',
    'الرياضيات',
    'الفيزياء',
    'الكيمياء',
    'الأحياء',
  ];

  static const Map<String, String> reactionEmojis = {
    'lk': '👍',
    'hr': '❤️',
    'lf': '😂',
    'an': '😡',
    'wo': '😮',
    'sd': '😢',
  };

  static String roleLabel(String role) => roleLabels[role] ?? role;

  static bool isAdmin(String role) =>
      role == 'admin' || role == 'owner' || role == 'deputy';

  static bool isTeacherScope(String role) =>
      role == 'teacher' || role == 'group_admin';

  static bool isManager(String role) => isAdmin(role) || isTeacherScope(role);

  static bool isFullAdmin(String role) => role == 'admin' || role == 'owner';

  static bool canToggleLock(String role) =>
      role == 'owner' || role == 'admin' || role == 'deputy';

  static bool isStaff(String role) => role.isNotEmpty && role != 'student' && role != 'guest';
}
