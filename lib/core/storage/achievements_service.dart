import 'package:imtihanani/core/utils/app_log.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'prefs_storage.dart';

class AchievementBadge {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final String metricKey;
  final int target;

  const AchievementBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.metricKey,
    required this.target,
  });
}

const List<AchievementBadge> kAchievementBadges = [
  AchievementBadge(
    id: 'first_quiz',
    title: 'الانطلاقة الأولى',
    description: 'أكمل أول اختبار أونلاين بنجاح.',
    icon: Icons.rocket_launch_rounded,
    color: Color(0xFF2563EB),
    metricKey: 'quizzes_done',
    target: 1,
  ),
  AchievementBadge(
    id: 'five_quizzes',
    title: 'المنافس المثابر',
    description: 'أكمل 5 اختبارات أونلاين.',
    icon: Icons.military_tech_rounded,
    color: Color(0xFF7C3AED),
    metricKey: 'quizzes_done',
    target: 5,
  ),
  AchievementBadge(
    id: 'perfect_score',
    title: 'العلامة الكاملة',
    description: 'حقّق 100% في أي اختبار أونلاين.',
    icon: Icons.workspace_premium_rounded,
    color: Color(0xFFF59E0B),
    metricKey: 'perfect_quizzes',
    target: 1,
  ),
  AchievementBadge(
    id: 'pomo_starter',
    title: 'شرارة التركيز',
    description: 'أنهِ أول جلسة دراسة فردية (بومودورو).',
    icon: Icons.local_fire_department_rounded,
    color: Color(0xFFEA580C),
    metricKey: 'solo_sessions',
    target: 1,
  ),
  AchievementBadge(
    id: 'pomo_master',
    title: 'بطل التركيز',
    description: 'أتمّ 5 جلسات دراسة فردية.',
    icon: Icons.timer_rounded,
    color: Color(0xFF0D9488),
    metricKey: 'solo_sessions',
    target: 5,
  ),
  AchievementBadge(
    id: 'hundred_mins',
    title: 'ماراثون الـ 100 دقيقة',
    description: 'اجمع 100 دقيقة من الدراسة الفردية المركزة.',
    icon: Icons.bolt_rounded,
    color: Color(0xFF0284C7),
    metricKey: 'study_minutes',
    target: 100,
  ),
  AchievementBadge(
    id: 'mistake_slayer',
    title: 'صائد الأخطاء',
    description: 'أتقن وتجاوز 5 أخطاء من دفتر الأخطاء.',
    icon: Icons.auto_fix_high_rounded,
    color: Color(0xFFDC2626),
    metricKey: 'mistakes_cleared',
    target: 5,
  ),
  AchievementBadge(
    id: 'ministerial_hero',
    title: 'جاهز للوزاري',
    description: 'أكمل أول محاكي امتحان وزاري من 100.',
    icon: Icons.assignment_turned_in_rounded,
    color: Color(0xFF059669),
    metricKey: 'ministerial_sims',
    target: 1,
  ),
  AchievementBadge(
    id: 'ministerial_90',
    title: 'نجم التسعينات',
    description: 'حقّق 90+ في محاكي الامتحان الوزاري.',
    icon: Icons.star_rounded,
    color: Color(0xFFD97706),
    metricKey: 'ministerial_90',
    target: 1,
  ),
  AchievementBadge(
    id: 'notes_keeper',
    title: 'حافظ القوانين',
    description: 'راجع 10 ملاحظات في خطة التكرار المتباعد.',
    icon: Icons.psychology_rounded,
    color: Color(0xFF9333EA),
    metricKey: 'notes_reviewed',
    target: 10,
  ),
];

class AchievementsService {
  static const String _metricsKey = 'achievements_metrics_v1';
  static const String _unlockedKey = 'achievements_unlocked_v1';

  static Map<String, int> loadMetrics() {
    final raw = PrefsStorage.getString(_metricsKey);
    if (raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
        );
      }
    } catch (error, stack) {
      AppLog.error('achievements_service', error, stack);
    }
    return {};
  }

  static Set<String> loadUnlockedIds() {
    final raw = PrefsStorage.getString(_unlockedKey);
    if (raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toSet();
      }
    } catch (error, stack) {
      AppLog.error('achievements_service', error, stack);
    }
    return {};
  }

  static Future<List<AchievementBadge>> incrementMetric(
    String metricKey, {
    int delta = 1,
  }) async {
    final metrics = loadMetrics();
    metrics[metricKey] = (metrics[metricKey] ?? 0) + delta;
    await PrefsStorage.setString(_metricsKey, jsonEncode(metrics));

    final unlocked = loadUnlockedIds();
    final newlyUnlocked = <AchievementBadge>[];
    for (final b in kAchievementBadges) {
      if (!unlocked.contains(b.id) && (metrics[b.metricKey] ?? 0) >= b.target) {
        unlocked.add(b.id);
        newlyUnlocked.add(b);
      }
    }
    if (newlyUnlocked.isNotEmpty) {
      await PrefsStorage.setString(_unlockedKey, jsonEncode(unlocked.toList()));
    }
    return newlyUnlocked;
  }

  static String rankTitle(int unlockedCount) {
    if (unlockedCount >= 8) return 'أسطورة السادس 🏆';
    if (unlockedCount >= 5) return 'نخبة الوزاري 🌟';
    if (unlockedCount >= 2) return 'مثابر السادس 🔥';
    return 'مبتدئ طموح 🚀';
  }
}
