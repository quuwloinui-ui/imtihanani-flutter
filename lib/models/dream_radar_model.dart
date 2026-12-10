import 'package:flutter/material.dart';

class DreamCollege {
  final String id;
  final String name;
  final String university;
  final double cutoff;
  final String category;
  final IconData icon;

  const DreamCollege({
    required this.id,
    required this.name,
    required this.university,
    required this.cutoff,
    required this.category,
    required this.icon,
  });
}

const List<DreamCollege> kIraqiDreamColleges = [
  DreamCollege(
    id: 'med_baghdad',
    name: 'كلية الطب العام',
    university: 'جامعة بغداد',
    cutoff: 99.6,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_mosul',
    name: 'كلية الطب العام',
    university: 'جامعة الموصل',
    cutoff: 99.0,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_basra',
    name: 'كلية الطب العام',
    university: 'جامعة البصرة',
    cutoff: 99.1,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'dentistry',
    name: 'طب الأسنان',
    university: 'الجامعات الحكومية',
    cutoff: 98.3,
    category: 'المجموعة الطبية',
    icon: Icons.health_and_safety_rounded,
  ),
  DreamCollege(
    id: 'pharmacy',
    name: 'كلية الصيدلة',
    university: 'الجامعات الحكومية',
    cutoff: 98.0,
    category: 'المجموعة الطبية',
    icon: Icons.medication_rounded,
  ),
  DreamCollege(
    id: 'arch_eng',
    name: 'الهندسة المعمارية',
    university: 'جامعة بغداد / التكنولوجية',
    cutoff: 95.5,
    category: 'الهندسة',
    icon: Icons.architecture_rounded,
  ),
  DreamCollege(
    id: 'ai_eng',
    name: 'هندسة الحاسوب والذكاء الاصطناعي',
    university: 'الجامعة التكنولوجية',
    cutoff: 94.0,
    category: 'الهندسة',
    icon: Icons.memory_rounded,
  ),
  DreamCollege(
    id: 'civil_eng',
    name: 'الهندسة المدنية',
    university: 'الجامعات الحكومية',
    cutoff: 91.5,
    category: 'الهندسة',
    icon: Icons.apartment_rounded,
  ),
  DreamCollege(
    id: 'nursing',
    name: 'كلية التمريض',
    university: 'الجامعات الحكومية',
    cutoff: 92.5,
    category: 'المجموعة الطبية',
    icon: Icons.favorite_rounded,
  ),
  DreamCollege(
    id: 'cs_science',
    name: 'علوم الحاسوب وتكنولوجيا المعلومات',
    university: 'الجامعات الحكومية',
    cutoff: 88.0,
    category: 'التقنية والعلوم',
    icon: Icons.computer_rounded,
  ),
  DreamCollege(
    id: 'law',
    name: 'كلية القانون',
    university: 'الجامعات الحكومية',
    cutoff: 85.0,
    category: 'الإنسانية',
    icon: Icons.gavel_rounded,
  ),
  DreamCollege(
    id: 'edu_science',
    name: 'كلية التربية للعلوم الصرفة',
    university: 'الجامعات الحكومية',
    cutoff: 82.0,
    category: 'التقنية والعلوم',
    icon: Icons.school_rounded,
  ),
];

enum SubjectScoreSource {
  exam,
  manual,
  baseline,
}

class SubjectRadarEntry {
  final String subject;
  final double score;
  final SubjectScoreSource source;
  final int examCount;

  const SubjectRadarEntry({
    required this.subject,
    required this.score,
    required this.source,
    this.examCount = 0,
  });
}

class LostMarksDiagnostic {
  final String subject;
  final double currentScore;
  final double targetScore;
  final double averageImpact;
  final String keyChapter;
  final String tip;

  const LostMarksDiagnostic({
    required this.subject,
    required this.currentScore,
    required this.targetScore,
    required this.averageImpact,
    required this.keyChapter,
    required this.tip,
  });
}

class WeeklyGapTask {
  final String id;
  final String subject;
  final String title;
  final String gainHint;
  final bool done;

  const WeeklyGapTask({
    required this.id,
    required this.subject,
    required this.title,
    required this.gainHint,
    this.done = false,
  });

  WeeklyGapTask copyWith({bool? done}) => WeeklyGapTask(
        id: id,
        subject: subject,
        title: title,
        gainHint: gainHint,
        done: done ?? this.done,
      );
}
