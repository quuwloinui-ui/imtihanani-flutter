import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/data/biology_comparisons_2027.dart';
import '../../core/data/biology_comparisons_salem_2027.dart';
import '../../core/data/biology_edutv_2027.dart';
import '../../core/data/biology_origin_2027.dart';
import '../../core/data/biology_location_function_2027.dart';
import '../../core/data/biology_blanks_2027.dart';
import '../../core/data/biology_genetics_2027.dart';
import '../../core/data/arabic_poems_2027.dart';
import '../../core/data/arabic_poets_summary_2027.dart';
import '../../core/data/arabic_grammar_charts_2027.dart';
import '../../core/data/english_passages_2027.dart';
import '../../core/data/english_unseen_2027.dart';
import '../../core/data/english_spelling_2027.dart';
import '../../core/data/english_matching_2027.dart';
import '../../core/data/english_verbs_2027.dart';
import '../../core/data/math_laws_2027.dart';
import '../../core/data/physics_laws_2027.dart';
import '../../core/data/subject_notes_2027.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../services/study_pdf_service.dart';
import '../../widgets/status_tag.dart';

part 'notes_comparisons.dart';
part 'notes_navigation.dart';
part 'notes_grammar.dart';
part 'notes_literature.dart';
part 'notes_poems.dart';
part 'notes_sections.dart';
part 'notes_edu_tv.dart';
part 'notes_english_reading.dart';
part 'notes_english_practice.dart';
part 'notes_laws.dart';
part 'notes_biology.dart';
part 'notes_cards.dart';

class _SectionCardSpec {
  const _SectionCardSpec({
    required this.category,
    required this.titleBuilder,
    required this.icon,
    required this.accent,
    required this.emptyHint,
    this.subjectOnly,
  });

  final String category;
  final String Function(String subject) titleBuilder;
  final IconData icon;
  final Color accent;
  final String emptyHint;
  final String? subjectOnly;
}

class SubjectNotesScreen extends StatefulWidget {
  const SubjectNotesScreen({super.key, this.initialSubject});

  final String? initialSubject;

  @override
  State<SubjectNotesScreen> createState() => _SubjectNotesScreenState();
}

class _SubjectNotesScreenState extends State<SubjectNotesScreen> {
  String? _selectedSubject;
  String? _selectedCategory; // null => شاشة مربعات أقسام المادة، 'الكل' أو تصنيف => المحتوى
  String _selectedTopic = 'الكل';
  final _searchCtrl = TextEditingController();
  String? _selectedPassageId;
  int _selectedPassageTabIndex = 0;
  String _selectedMatchingUnit = 'الكل';
  int _selectedMathChapterIndex = 0;
  int _selectedPhysicsChapterIndex = 0;
  final Set<String> _masteredTitles = <String>{};
  final Set<String> _expandedComparisonIds = <String>{};
  final Set<String> _expandedMindMapIds = <String>{'arb_sum_001'};
  final Set<String> _expandedPoemIds = <String>{'arb_poem_001'};
  String _selectedEduTvType = 'الكل';
  bool _hideBioOrigins = false;
  bool _hideBioBlanks = false;
  final Set<String> _revealedBioIds = <String>{};
  final Set<String> _expandedGeneticsIds = <String>{'bio_gen_001'};

  static final List<BiologyComparisonTable> _allBiologyComparisons = [
    ...kBiologyComparisons2027,
    ...kBiologyComparisonsMinisterial2027,
  ];

  static final List<_SectionCardSpec> _sectionSpecs = [
    _SectionCardSpec(
      category: 'تعاريف',
      titleBuilder: (s) => 'تعاريف $s',
      icon: Icons.menu_book_rounded,
      accent: const Color(0xFF2563EB),
      emptyHint: 'سيتم إضافة تعاريف هذه المادة قريباً ✨',
    ),
    _SectionCardSpec(
      category: 'تعاليل',
      titleBuilder: (s) => 'تعاليل $s',
      icon: Icons.lightbulb_rounded,
      accent: const Color(0xFFF59E0B),
      emptyHint: 'سيتم إضافة تعاليل هذه المادة قريباً ✨',
    ),
    _SectionCardSpec(
      category: 'الأدوار والأطوار',
      titleBuilder: (_) => 'الأدوار والأطوار',
      icon: Icons.timeline_rounded,
      accent: const Color(0xFF0EA5E9),
      emptyHint: 'سيتم إضافة الأدوار والأطوار قريباً ✨',
      subjectOnly: 'الأحياء',
    ),
    _SectionCardSpec(
      category: 'المجموعات الكروموسومية',
      titleBuilder: (_) => 'المجموعات الكروموسومية',
      icon: Icons.table_chart_rounded,
      accent: const Color(0xFFEC4899),
      emptyHint: 'سيتم إضافة المجموعات الكروموسومية قريباً ✨',
      subjectOnly: 'الأحياء',
    ),
    _SectionCardSpec(
      category: 'المقارنات',
      titleBuilder: (_) => 'مقارنات الأحياء',
      icon: Icons.compare_arrows_rounded,
      accent: const Color(0xFF8B5CF6),
      emptyHint: 'سيتم إضافة المقارنات قريباً ✨',
      subjectOnly: 'الأحياء',
    ),
    _SectionCardSpec(
      category: 'التلفزيون التربوي',
      titleBuilder: (_) => 'التلفزيون التربوي',
      icon: Icons.live_tv_rounded,
      accent: const Color(0xFF06B6D4),
      emptyHint: 'سيتم إضافة أسئلة التلفزيون التربوي قريباً ✨',
      subjectOnly: 'الأحياء',
    ),
    _SectionCardSpec(
      category: 'ما منشأ',
      titleBuilder: (_) => 'ما منشأ',
      icon: Icons.eco_rounded,
      accent: const Color(0xFF10B981),
      emptyHint: 'سيتم إضافة أسئلة ما منشأ قريباً ✨',
      subjectOnly: 'الأحياء',
    ),
    _SectionCardSpec(
      category: 'الموقع والوظيفة',
      titleBuilder: (_) => 'الموقع والوظيفة',
      icon: Icons.biotech_rounded,
      accent: const Color(0xFF0D9488),
      emptyHint: 'سيتم إضافة المواقع والوظائف قريباً ✨',
      subjectOnly: 'الأحياء',
    ),
    _SectionCardSpec(
      category: 'فراغات الأحياء',
      titleBuilder: (_) => 'فراغات الأحياء',
      icon: Icons.edit_note_rounded,
      accent: const Color(0xFF2563EB),
      emptyHint: 'سيتم إضافة فراغات الأحياء قريباً ✨',
      subjectOnly: 'الأحياء',
    ),
    _SectionCardSpec(
      category: 'مسائل وأفكار الوراثة',
      titleBuilder: (_) => 'مسائل وأفكار الوراثة',
      icon: Icons.science_rounded,
      accent: const Color(0xFF7C3AED),
      emptyHint: 'سيتم إضافة مسائل الوراثة قريباً ✨',
      subjectOnly: 'الأحياء',
    ),
    _SectionCardSpec(
      category: 'الثوابت الوزارية',
      titleBuilder: (_) => 'الثوابت الوزارية',
      icon: Icons.verified_rounded,
      accent: const Color(0xFF0EA5E9),
      emptyHint: 'سيتم إضافة الثوابت الوزارية قريباً ✨',
      subjectOnly: 'الفيزياء',
    ),
    _SectionCardSpec(
      category: 'صح وخطأ',
      titleBuilder: (_) => 'صح وخطأ',
      icon: Icons.rule_rounded,
      accent: const Color(0xFF10B981),
      emptyHint: 'سيتم إضافة أسئلة الصح والخطأ قريباً ✨',
      subjectOnly: 'الفيزياء',
    ),
    _SectionCardSpec(
      category: 'اختر الإجابة الصحيحة',
      titleBuilder: (_) => 'اختر الإجابة الصحيحة',
      icon: Icons.check_circle_outline_rounded,
      accent: const Color(0xFF6366F1),
      emptyHint: 'سيتم إضافة أسئلة اختر الإجابة الصحيحة قريباً ✨',
      subjectOnly: 'الفيزياء',
    ),
    _SectionCardSpec(
      category: 'علامَ يعتمد',
      titleBuilder: (_) => 'علامَ يعتمد',
      icon: Icons.account_tree_rounded,
      accent: const Color(0xFFF97316),
      emptyHint: 'سيتم إضافة أسئلة علامَ يعتمد قريباً ✨',
      subjectOnly: 'الفيزياء',
    ),
    _SectionCardSpec(
      category: 'أسئلة فكر',
      titleBuilder: (_) => 'أسئلة فكر',
      icon: Icons.psychology_rounded,
      accent: const Color(0xFFEC4899),
      emptyHint: 'سيتم إضافة أسئلة فكر قريباً ✨',
      subjectOnly: 'الفيزياء',
    ),
    _SectionCardSpec(
      category: 'ما الغرض / الفائدة',
      titleBuilder: (_) => 'ما الغرض / الفائدة',
      icon: Icons.help_outline_rounded,
      accent: const Color(0xFF14B8A6),
      emptyHint: 'سيتم إضافة أسئلة ما الغرض / الفائدة قريباً ✨',
      subjectOnly: 'الفيزياء',
    ),
    _SectionCardSpec(
      category: 'أحكام التلاوة',
      titleBuilder: (_) => 'أحكام التلاوة',
      icon: Icons.menu_book_rounded,
      accent: const Color(0xFF059669),
      emptyHint: 'سيتم إضافة أحكام التلاوة قريباً ✨',
      subjectOnly: 'التربية الإسلامية',
    ),
    _SectionCardSpec(
      category: 'صيغ الشعراء',
      titleBuilder: (_) => 'صيغ الشعراء',
      icon: Icons.person_search_rounded,
      accent: const Color(0xFF2563EB),
      emptyHint: 'سيتم إضافة صيغ الشعراء قريباً ✨',
      subjectOnly: 'اللغة العربية',
    ),
    _SectionCardSpec(
      category: 'معاني الأدب',
      titleBuilder: (_) => 'معاني الأدب',
      icon: Icons.menu_book_rounded,
      accent: const Color(0xFFE11D48),
      emptyHint: 'سيتم إضافة معاني الأدب قريباً ✨',
      subjectOnly: 'اللغة العربية',
    ),
    _SectionCardSpec(
      category: 'ولادة ووفاة الشعراء',
      titleBuilder: (_) => 'ولادة ووفاة الشعراء',
      icon: Icons.cake_rounded,
      accent: const Color(0xFFF59E0B),
      emptyHint: 'سيتم إضافة ولادة ووفاة الشعراء قريباً ✨',
      subjectOnly: 'اللغة العربية',
    ),
    _SectionCardSpec(
      category: 'ملخص الشعراء',
      titleBuilder: (_) => 'ملخص الشعراء',
      icon: Icons.hub_rounded,
      accent: const Color(0xFF7C3AED),
      emptyHint: 'سيتم إضافة ملخص الشعراء قريباً ✨',
      subjectOnly: 'اللغة العربية',
    ),
    _SectionCardSpec(
      category: 'قصائد الأدب',
      titleBuilder: (_) => 'قصائد الأدب',
      icon: Icons.format_quote_rounded,
      accent: const Color(0xFF0F766E),
      emptyHint: 'سيتم إضافة قصائد الأدب قريباً ✨',
      subjectOnly: 'اللغة العربية',
    ),
    _SectionCardSpec(
      category: 'كيف تقرأ متشابهات الأدب',
      titleBuilder: (_) => 'كيف تقرأ متشابهات الأدب',
      icon: Icons.compare_rounded,
      accent: const Color(0xFF9333EA),
      emptyHint: 'سيتم إضافة متشابهات الأدب قريباً ✨',
      subjectOnly: 'اللغة العربية',
    ),
    _SectionCardSpec(
      category: 'القواعد',
      titleBuilder: (_) => 'القواعد',
      icon: Icons.rule_folder_rounded,
      accent: const Color(0xFF059669),
      emptyHint: 'سيتم إضافة ملاحظات القواعد قريباً ✨',
      subjectOnly: 'اللغة العربية',
    ),
    _SectionCardSpec(
      category: 'ملاحظات مهمة',
      titleBuilder: (_) => 'ملاحظات مهمة',
      icon: Icons.auto_awesome_rounded,
      accent: const Color(0xFF059669),
      emptyHint: 'لا توجد ملاحظات مهمة مضافة بعد.',
    ),
    _SectionCardSpec(
      category: 'مسائل',
      titleBuilder: (s) =>
          (s == 'الرياضيات' || s == 'الفيزياء' || s == 'الكيمياء')
              ? 'مسائل وقوانين'
              : 'مسائل وتطبيقات',
      icon: Icons.calculate_rounded,
      accent: const Color(0xFF7C3AED),
      emptyHint: 'سيتم إضافة مسائل هذه المادة قريباً ✨',
    ),
  ];

  void _refresh(VoidCallback update) => setState(update);

  @override
  void initState() {
    super.initState();
    if (widget.initialSubject != null &&
        kSevenSubjects.contains(widget.initialSubject)) {
      _selectedSubject = widget.initialSubject;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  IconData _subjectIcon(String s) {
    return switch (s) {
      'التربية الإسلامية' => Icons.menu_book_rounded,
      'اللغة العربية' => Icons.auto_stories_rounded,
      'اللغة الإنكليزية' => Icons.translate_rounded,
      'الأحياء' => Icons.biotech_rounded,
      'الرياضيات' => Icons.calculate_rounded,
      'الفيزياء' => Icons.bolt_rounded,
      'الكيمياء' => Icons.science_rounded,
      _ => Icons.sticky_note_2_rounded,
    };
  }

  Color _subjectAccent(String s) {
    return switch (s) {
      'التربية الإسلامية' => const Color(0xFF059669),
      'اللغة العربية' => const Color(0xFFD97706),
      'اللغة الإنكليزية' => const Color(0xFF2563EB),
      'الأحياء' => const Color(0xFF16A34A),
      'الرياضيات' => const Color(0xFF7C3AED),
      'الفيزياء' => const Color(0xFF0284C7),
      'الكيمياء' => const Color(0xFFE11D48),
      _ => const Color(0xFF4F46E5),
    };
  }

  TagTone _categoryTone(String cat) {
    return switch (cat) {
      'تعاريف' => TagTone.primary,
      'تعاليل' => TagTone.orange,
      'ملاحظات مهمة' => TagTone.green,
      'مسائل' => TagTone.primary,
      'الأدوار والأطوار' => TagTone.green,
      'الثوابت الوزارية' => TagTone.primary,
      'صح وخطأ' => TagTone.green,
      'اختر الإجابة الصحيحة' => TagTone.primary,
      'علامَ يعتمد' => TagTone.orange,
      'أسئلة فكر' => TagTone.primary,
      'ما الغرض / الفائدة' => TagTone.green,
      'أحكام التلاوة' => TagTone.green,
      'صيغ الشعراء' => TagTone.primary,
      'معاني الأدب' => TagTone.orange,
      'ولادة ووفاة الشعراء' => TagTone.orange,
      'ملخص الشعراء' => TagTone.primary,
      'قصائد الأدب' => TagTone.green,
      'كيف تقرأ متشابهات الأدب' => TagTone.orange,
      'القواعد' => TagTone.green,
      _ => TagTone.neutral,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: _selectedSubject == null
          ? _buildSubjectsGrid(c)
          : _selectedCategory == null
              ? _buildSectionsGrid(c, _selectedSubject!)
              : _buildSectionContent(c, _selectedSubject!, _selectedCategory!),
    );
  }

}

