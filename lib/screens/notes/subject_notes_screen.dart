import 'package:flutter/material.dart';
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

  Color _ploidyAccent(String topic) {
    if (topic.contains('احادية')) return const Color(0xFF0EA5E9);
    if (topic.contains('ثنائية')) return const Color(0xFF10B981);
    if (topic.contains('ثلاثية')) return const Color(0xFFF59E0B);
    if (topic.contains('رباعية')) return const Color(0xFFEC4899);
    return const Color(0xFF6366F1);
  }

  String _ploidyBadge(String topic) {
    if (topic.contains('احادية')) return '1س';
    if (topic.contains('ثنائية')) return '2س';
    if (topic.contains('ثلاثية')) return '3س';
    if (topic.contains('رباعية')) return '4س';
    return 'س';
  }

  List<Widget> _buildChromosomesTableGroups(
    AppThemeColors c,
    List<SubjectNoteItem> items,
  ) {
    final grouped = <String, List<SubjectNoteItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.topic, () => <SubjectNoteItem>[]).add(item);
    }

    return grouped.entries.map((entry) {
      final groupTitle = entry.key;
      final rows = entry.value;
      final accent = _ploidyAccent(groupTitle);
      final badge = _ploidyBadge(groupTitle);

      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    accent.withValues(alpha: 0.22),
                    accent.withValues(alpha: 0.08),
                  ],
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                ),
                border: Border(
                  bottom: BorderSide(color: accent.withValues(alpha: 0.25)),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'المجموعة الكروموسومية · $groupTitle',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14.5,
                        color: c.text,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.surface.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: accent.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      '${rows.length}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  color: c.border.withValues(alpha: 0.55),
                ),
              InkWell(
                onTap: () {
                  final key = '${rows[i].subject}|${rows[i].id}';
                  setState(() {
                    if (_masteredTitles.contains(key)) {
                      _masteredTitles.remove(key);
                    } else {
                      _masteredTitles.add(key);
                    }
                  });
                },
                onLongPress: () {
                  Clipboard.setData(
                    ClipboardData(text: '${rows[i].title} (${rows[i].topic})'),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('تم نسخ الصف'),
                      duration: Duration(milliseconds: 900),
                    ),
                  );
                },
                child: Container(
                  color: i.isEven
                      ? Colors.transparent
                      : c.bg.withValues(alpha: 0.35),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _masteredTitles.contains(
                                  '${rows[i].subject}|${rows[i].id}')
                              ? c.ok.withValues(alpha: 0.18)
                              : accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: _masteredTitles.contains(
                                    '${rows[i].subject}|${rows[i].id}')
                                ? c.ok
                                : accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          rows[i].title,
                          style: TextStyle(
                            fontSize: 13.2,
                            height: 1.45,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                      ),
                      if (rows[i].example.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B)
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFF59E0B)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            rows[i].example,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFF59E0B),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }).toList();
  }

  Widget _buildComparisonsSection(AppThemeColors c, String subject) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final accent = const Color(0xFF8B5CF6);
    final availableTopics = <String>[
      'الكل',
      ...{for (final t in _allBiologyComparisons) t.topic},
    ];
    final effectiveTopic =
        availableTopics.contains(_selectedTopic) ? _selectedTopic : 'الكل';

    final items = _allBiologyComparisons.where((t) {
      if (effectiveTopic != 'الكل' && t.topic != effectiveTopic) return false;
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.topic.toLowerCase().contains(q) ||
          t.headers.any((h) => h.toLowerCase().contains(q));
    }).toList();

    final done = items
        .where((t) => _masteredTitles.contains('cmp|${t.id}'))
        .length;
    final ratio = items.isEmpty ? 0.0 : done / items.length;

    return ListView(
      key: const ValueKey('bio_comparisons_list'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text('أقسام $subject'),
            ),
            const Spacer(),
            Text(
              'اضغط على أي مقارنة لعرض الجدول',
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.16), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.compare_arrows_rounded,
                    color: accent, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مقارنات الأحياء',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_allBiologyComparisons.length} جدول مقارنة لكافة الفصول',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث باسم المقارنة…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: availableTopics.map((topic) {
              final active = effectiveTopic == topic;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(
                    topic == 'الكل' ? 'كل الفصول' : topic,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedTopic = topic),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.emoji_events_rounded, size: 18, color: c.ok),
                    const SizedBox(width: 6),
                    Text(
                      'إنجازك: $done / ${items.length}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${(ratio * 100).round()}%',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: c.ok,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: ratio),
                    duration: const Duration(milliseconds: 350),
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 7,
                      backgroundColor: c.border.withValues(alpha: 0.45),
                      valueColor: AlwaysStoppedAnimation<Color>(c.ok),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'لا توجد مقارنة مطابقة للبحث.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 13),
              ),
            ),
          )
        else
          ...items.map((t) {
            final expanded = _expandedComparisonIds.contains(t.id);
            final mastered = _masteredTitles.contains('cmp|${t.id}');
            return _buildComparisonCard(c, accent, t, expanded, mastered);
          }),
      ],
    );
  }

  Widget _buildComparisonCard(
    AppThemeColors c,
    Color accent,
    BiologyComparisonTable item,
    bool expanded,
    bool mastered,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: mastered
              ? c.ok.withValues(alpha: 0.55)
              : expanded
                  ? accent.withValues(alpha: 0.55)
                  : c.border,
          width: expanded ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                if (expanded) {
                  _expandedComparisonIds.remove(item.id);
                } else {
                  _expandedComparisonIds.add(item.id);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (mastered ? c.ok : accent).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      mastered
                          ? Icons.check_circle_rounded
                          : Icons.table_rows_rounded,
                      size: 19,
                      color: mastered ? c.ok : accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 13.8,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${item.topic} · ${item.rows.length} نقاط',
                          style: TextStyle(
                            fontSize: 11.2,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: expanded ? accent : c.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final minTableWidth = item.headers.length >= 4
                                ? 620.0
                                : item.headers.length == 3
                                    ? 500.0
                                    : constraints.maxWidth;
                            final table = Container(
                              width: minTableWidth > constraints.maxWidth
                                  ? minTableWidth
                                  : constraints.maxWidth,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.35),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Table(
                                border: TableBorder(
                                  horizontalInside: BorderSide(
                                    color: c.border.withValues(alpha: 0.65),
                                    width: 1,
                                  ),
                                  verticalInside: BorderSide(
                                    color: c.border.withValues(alpha: 0.65),
                                    width: 1,
                                  ),
                                ),
                                columnWidths: item.headers.length == 4
                                    ? const {
                                        0: FlexColumnWidth(0.85),
                                        1: FlexColumnWidth(1.2),
                                        2: FlexColumnWidth(1.2),
                                        3: FlexColumnWidth(1.2),
                                      }
                                    : item.headers.length == 3
                                        ? const {
                                            0: FlexColumnWidth(0.9),
                                            1: FlexColumnWidth(1.3),
                                            2: FlexColumnWidth(1.3),
                                          }
                                        : null,
                                children: [
                                  TableRow(
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.18),
                                    ),
                                    children: item.headers.map((h) {
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 10),
                                        child: Text(
                                          h,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w900,
                                            color: c.text,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  for (var r = 0; r < item.rows.length; r++)
                                    TableRow(
                                      decoration: BoxDecoration(
                                        color: r.isEven
                                            ? Colors.transparent
                                            : c.bg.withValues(alpha: 0.35),
                                      ),
                                      children: item.rows[r].map((cell) {
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 9),
                                          child: Text(
                                            cell,
                                            style: TextStyle(
                                              fontSize: 12.2,
                                              height: 1.5,
                                              color: c.text,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                ],
                              ),
                            );

                            if (minTableWidth > constraints.maxWidth) {
                              return SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: table,
                              );
                            }
                            return table;
                          },
                        ),
                        if (item.note.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFF59E0B)
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              item.note,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFF59E0B),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  setState(() {
                                    if (mastered) {
                                      _masteredTitles.remove('cmp|${item.id}');
                                    } else {
                                      _masteredTitles.add('cmp|${item.id}');
                                    }
                                  });
                                },
                                icon: Icon(
                                  mastered
                                      ? Icons.check_circle_rounded
                                      : Icons.check_circle_outline_rounded,
                                  size: 17,
                                  color: mastered ? c.ok : accent,
                                ),
                                label: Text(
                                  mastered ? 'تم الإتقان ✓' : 'فهمتها ✓',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: mastered ? c.ok : accent,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'نسخ المقارنة',
                              onPressed: () {
                                final buf = StringBuffer()
                                  ..writeln(item.title)
                                  ..writeln(item.headers.join(' | '));
                                for (final row in item.rows) {
                                  buf.writeln(row.join(' | '));
                                }
                                Clipboard.setData(
                                  ClipboardData(text: buf.toString()),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('تم نسخ جدول المقارنة'),
                                    duration: Duration(milliseconds: 900),
                                  ),
                                );
                              },
                              icon: Icon(Icons.copy_rounded,
                                  size: 18, color: c.muted),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  // ─── المستوى 1: مربعات المواد السبعة (نفس تصميم الرئيسية) ───
  Widget _buildSubjectsGrid(AppThemeColors c) {
    return ListView(
      key: const ValueKey('notes_subjects_grid'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.grid_view_rounded, color: c.primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'اختر المادة الدراسية',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'تعاريف، تعاليل، ملاحظات مهمة، ومسائل مرتّبة لكل مادة.',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: kSevenSubjects.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.24,
          ),
          itemBuilder: (context, idx) {
            final subj = kSevenSubjects[idx];
            final accent = _subjectAccent(subj);
            final total =
                kSubjectNotes2027.where((n) => n.subject == subj).length;
            final chapters = {
              for (final n in kSubjectNotes2027)
                if (n.subject == subj) n.topic,
            }.length;
            return _GridTileCard(
              title: subj,
              subtitle: subj == 'الأحياء'
                  ? '${total + kBiologyOrigins2027.length + kBiologyLocationFunctions2027.length + kBiologyBlanks2027.length + kBiologyGenetics2027.length} عنصر · منشأ، موقع ووظيفة، فراغات، وراثة'
                  : subj == 'اللغة الإنكليزية'
                  ? '${kEnglishPassages2027.length} قطعة · ${kEnglishVerbs2027.length} فعل · 6 أقسام'
                  : subj == 'الرياضيات'
                      ? '${kMathLaws2027.length} فصول قوانين · $total ملاحظة ومسألة'
                      : subj == 'الفيزياء'
                          ? '${kPhysicsLaws2027.length} أبواب قوانين · $total ملاحظة ومسألة'
                          : (total > 0 ? '$total عنصر · $chapters فصول' : 'قريباً ✨'),
              icon: _subjectIcon(subj),
              accent: accent,
              colors: c,
              onTap: () {
                setState(() {
                  _selectedSubject = subj;
                  _selectedCategory = null;
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            );
          },
        ),
      ],
    );
  }

  // ─── المستوى 2: مربعات أقسام المادة (كل فكرة في مربع مستقل) ───
  Widget _buildSectionsGrid(AppThemeColors c, String subject) {
    final accent = _subjectAccent(subject);
    final subjectItems =
        kSubjectNotes2027.where((n) => n.subject == subject).toList();

    return ListView(
      key: ValueKey('notes_sections_$subject'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedSubject = null;
                  _selectedCategory = null;
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('كل المواد'),
            ),
            const Spacer(),
            if (subjectItems.isNotEmpty)
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedCategory = 'الكل';
                    _selectedTopic = 'الكل';
                  });
                },
                icon: Icon(Icons.list_alt_rounded, size: 18, color: accent),
                label: Text(
                  'عرض الكل (${subjectItems.length})',
                  style: TextStyle(fontWeight: FontWeight.w800, color: accent),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.14), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(_subjectIcon(subject), color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'اختر القسم الذي تريد مراجعته الآن.',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (subject == 'اللغة العربية')
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.24,
            children: [
              _GridTileCard(
                title: 'الأدب',
                subtitle:
                    '${subjectItems.where((n) => n.category == 'صيغ الشعراء' || n.category == 'معاني الأدب' || n.category == 'ولادة ووفاة الشعراء' || n.category == 'تعاريف' || n.category == 'كيف تقرأ متشابهات الأدب').length + kArabicPoetsSummary2027.length + kArabicPoems2027.length} عنصر · 7 أقسام',
                icon: Icons.auto_stories_rounded,
                accent: const Color(0xFF0EA5E9),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'الأدب';
                    _selectedTopic = 'الكل';
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'القواعد',
                subtitle:
                    '${subjectItems.where((n) => n.category == 'ملاحظات مهمة').length} ملاحظة · ${kArabicGrammarCharts2027.length} مخططات صورية',
                icon: Icons.rule_folder_rounded,
                accent: const Color(0xFF059669),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'القواعد';
                    _selectedTopic = 'الكل';
                    _searchCtrl.clear();
                  });
                },
              ),
            ],
          )
        else if (subject == 'اللغة الإنكليزية')
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.24,
            children: [
              _GridTileCard(
                title: 'القطع الاستيعابية',
                subtitle: '${kEnglishPassages2027.length} قطعة · نوافذ تفاعلية',
                icon: Icons.article_rounded,
                accent: const Color(0xFF0EA5E9),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'القطع الاستيعابية';
                    _selectedPassageId = null;
                    _selectedPassageTabIndex = 0;
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'القطعة الخارجية',
                subtitle: '${kEnglishUnseen2027.length} أقسام · قواعد وأمثلة',
                icon: Icons.find_in_page_rounded,
                accent: const Color(0xFF8B5CF6),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'القطعة الخارجية';
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'الإملاءات',
                subtitle: '${kEnglishSpelling2027.length - 1} أنواع · قواعد وأمثلة',
                icon: Icons.spellcheck_rounded,
                accent: const Color(0xFF10B981),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'الإملاءات';
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'التوصيلات',
                subtitle: '${kEnglishMatching2027.length} تمرين · اليونت 1-6',
                icon: Icons.compare_arrows_rounded,
                accent: const Color(0xFFF59E0B),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'التوصيلات';
                    _selectedMatchingUnit = 'الكل';
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'تصاريف الأفعال',
                subtitle: '${kEnglishVerbs2027.length} فعل شاذ · جدول مرتب',
                icon: Icons.table_chart_rounded,
                accent: const Color(0xFFEC4899),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'تصاريف الأفعال';
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'ملاحظات مهمة',
                subtitle:
                    '${subjectItems.where((n) => n.category == 'ملاحظات مهمة').length} ملاحظة',
                icon: Icons.sticky_note_2_rounded,
                accent: const Color(0xFF6366F1),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'ملاحظات مهمة';
                    _selectedTopic = 'الكل';
                    _searchCtrl.clear();
                  });
                },
              ),
            ],
          )
        else if (subject == 'الرياضيات')
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.24,
            children: [
              _GridTileCard(
                title: 'قوانين الرياضيات',
                subtitle: '${kMathLaws2027.length} أقسام · القوانين والفصول 1-6',
                icon: Icons.functions_rounded,
                accent: const Color(0xFF0EA5E9),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'قوانين الرياضيات';
                    _selectedMathChapterIndex = 0;
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'ملاحظات مهمة',
                subtitle:
                    '${subjectItems.where((n) => n.category == 'ملاحظات مهمة').length} ملاحظة',
                icon: Icons.sticky_note_2_rounded,
                accent: const Color(0xFF10B981),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'ملاحظات مهمة';
                    _selectedTopic = 'الكل';
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'مسائل وقوانين',
                subtitle:
                    '${subjectItems.where((n) => n.category == 'مسائل').length} مسألة',
                icon: Icons.calculate_rounded,
                accent: const Color(0xFF7C3AED),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'مسائل';
                    _selectedTopic = 'الكل';
                    _searchCtrl.clear();
                  });
                },
              ),
            ],
          )
        else if (subject == 'الفيزياء')
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.24,
            children: [
              _GridTileCard(
                title: 'قوانين الفيزياء',
                subtitle: '${kPhysicsLaws2027.length} أبواب · الفصول 1-8',
                icon: Icons.bolt_rounded,
                accent: const Color(0xFF0EA5E9),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'قوانين الفيزياء';
                    _selectedPhysicsChapterIndex = 0;
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'الثوابت الوزارية',
                subtitle:
                    '${subjectItems.where((n) => n.category == 'الثوابت الوزارية').length} ثابت',
                icon: Icons.verified_rounded,
                accent: const Color(0xFF06B6D4),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'الثوابت الوزارية';
                    _selectedTopic = 'الكل';
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'ملاحظات مهمة',
                subtitle:
                    '${subjectItems.where((n) => n.category == 'ملاحظات مهمة').length} ملاحظة',
                icon: Icons.sticky_note_2_rounded,
                accent: const Color(0xFF10B981),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'ملاحظات مهمة';
                    _selectedTopic = 'الكل';
                    _searchCtrl.clear();
                  });
                },
              ),
              _GridTileCard(
                title: 'مسائل وقوانين',
                subtitle:
                    '${subjectItems.where((n) => n.category == 'مسائل').length} مسألة',
                icon: Icons.calculate_rounded,
                accent: const Color(0xFF7C3AED),
                colors: c,
                onTap: () {
                  setState(() {
                    _selectedCategory = 'مسائل';
                    _selectedTopic = 'الكل';
                    _searchCtrl.clear();
                  });
                },
              ),
            ],
          )
        else
        Builder(
          builder: (context) {
            final specs = _sectionSpecs
                .where((s) => s.subjectOnly == null || s.subjectOnly == subject)
                .toList();
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: specs.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.24,
              ),
              itemBuilder: (context, idx) {
                final spec = specs[idx];
            final isBioComparisons =
                subject == 'الأحياء' && spec.category == 'المقارنات';
            final isBioEduTv =
                subject == 'الأحياء' && spec.category == 'التلفزيون التربوي';
            final isBioOrigins =
                subject == 'الأحياء' && spec.category == 'ما منشأ';
            final isBioLocFunc =
                subject == 'الأحياء' && spec.category == 'الموقع والوظيفة';
            final isBioBlanks =
                subject == 'الأحياء' && spec.category == 'فراغات الأحياء';
            final isBioGenetics =
                subject == 'الأحياء' && spec.category == 'مسائل وأفكار الوراثة';
            final count = isBioComparisons
                ? _allBiologyComparisons.length
                : isBioEduTv
                    ? kBiologyEduTv2027.length
                    : isBioOrigins
                        ? kBiologyOrigins2027.length
                        : isBioLocFunc
                            ? kBiologyLocationFunctions2027.length
                            : isBioBlanks
                                ? kBiologyBlanks2027.length
                                : isBioGenetics
                                    ? kBiologyGenetics2027.length
                                    : subjectItems
                                        .where((n) => n.category == spec.category)
                                        .length;
            final chapters = isBioComparisons
                ? {for (final t in _allBiologyComparisons) t.topic}.length
                : isBioEduTv
                    ? {for (final e in kBiologyEduTv2027) e.chapter}.length
                    : isBioOrigins
                        ? {for (final o in kBiologyOrigins2027) o.chapter}.length
                        : isBioLocFunc
                            ? {for (final l in kBiologyLocationFunctions2027) l.chapter}.length
                            : isBioBlanks
                                ? {for (final b in kBiologyBlanks2027) b.chapter}.length
                                : isBioGenetics
                                    ? {for (final g in kBiologyGenetics2027) g.topic}.length
                                    : {
                                        for (final n in subjectItems)
                                          if (n.category == spec.category) n.topic,
                                      }.length;
            return _GridTileCard(
              title: spec.titleBuilder(subject),
              subtitle: count > 0
                  ? '$count عنصر · $chapters فصول'
                  : 'قريباً ✨',
              icon: spec.icon,
              accent: spec.accent,
              colors: c,
                  onTap: () {
                    setState(() {
                      _selectedCategory = spec.category;
                      _selectedTopic = 'الكل';
                      _searchCtrl.clear();
                    });
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildArabicQawaidGrid(AppThemeColors c, String subject) {
    final notesCount = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'ملاحظات مهمة')
        .length;
    final topicsCount = {
      for (final n in kSubjectNotes2027)
        if (n.subject == subject && n.category == 'ملاحظات مهمة') n.topic,
    }.length;
    const accent = Color(0xFF059669);

    return ListView(
      key: const ValueKey('arabic_qawaid_grid'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text('أقسام $subject'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.14), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.rule_folder_rounded,
                  color: accent,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'القواعد — $subject',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'ملاحظات القواعد والمخططات الذهنية الصورية الشاملة.',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.24,
          children: [
            _GridTileCard(
              title: 'مخططات القواعد',
              subtitle: '${kArabicGrammarCharts2027.length} مخططات صورية',
              icon: Icons.account_tree_rounded,
              accent: const Color(0xFF0EA5E9),
              colors: c,
              onTap: () {
                setState(() {
                  _selectedCategory = 'مخططات القواعد';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'ملاحظات القواعد',
              subtitle: '$notesCount ملاحظة · $topicsCount فصول',
              icon: Icons.edit_note_rounded,
              accent: accent,
              colors: c,
              onTap: () {
                setState(() {
                  _selectedCategory = 'ملاحظات القواعد';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
          ],
        ),
      ],
    );
  }

  void _showFullScreenChartDialog(
    AppThemeColors c,
    ArabicGrammarChartItem chart,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        chart.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const Text(
                      'اسحب وكبّر للتفاصيل',
                      style: TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.7,
                  maxScale: 6.0,
                  child: Center(
                    child: Image.asset(
                      chart.assetPath,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGrammarChartsSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF0EA5E9);
    final q = _searchCtrl.text.trim().toLowerCase();
    final topics = <String>[
      'الكل',
      for (final ch in kArabicGrammarCharts2027) ch.topic,
    ];
    final effectiveTopic =
        topics.contains(_selectedTopic) ? _selectedTopic : 'الكل';

    final filtered = kArabicGrammarCharts2027.where((ch) {
      if (effectiveTopic != 'الكل' && ch.topic != effectiveTopic) return false;
      if (q.isEmpty) return true;
      return ch.title.toLowerCase().contains(q) ||
          ch.topic.toLowerCase().contains(q) ||
          ch.description.toLowerCase().contains(q);
    }).toList();

    return ListView(
      key: const ValueKey('arabic_grammar_charts_list'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = 'القواعد';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('القواعد'),
            ),
            const Spacer(),
            Text(
              '${filtered.length} مخطط',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.14), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.account_tree_rounded,
                  color: accent,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مخططات القواعد الصورية',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'اضغط على أي مخطط لفتحه بكامل الشاشة والتكبير.',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: topics.map((t) {
              final selected = t == effectiveTopic;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(t),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedTopic = t),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        ...filtered.map(
          (chart) => Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              chart.title,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                color: c.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              chart.description,
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'تكبير كامل الشاشة',
                        onPressed: () => _showFullScreenChartDialog(c, chart),
                        icon: const Icon(Icons.fullscreen_rounded),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => _showFullScreenChartDialog(c, chart),
                  child: Container(
                    color: Colors.white,
                    width: double.infinity,
                    child: InteractiveViewer(
                      minScale: 1.0,
                      maxScale: 4.0,
                      child: Image.asset(
                        chart.assetPath,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.24),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.summarize_rounded,
                                  size: 16,
                                  color: accent,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'ملخص الموضوع',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ...chart.summaryPoints.map(
                              (pt) => Padding(
                                padding: const EdgeInsets.only(bottom: 5),
                                child: Text(
                                  '• $pt',
                                  style: TextStyle(
                                    fontSize: 12.4,
                                    height: 1.5,
                                    color: c.text,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: const Color(0xFF6366F1).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color:
                                const Color(0xFF6366F1).withValues(alpha: 0.28),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.record_voice_over_rounded,
                                  size: 16,
                                  color: Color(0xFF4F46E5),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'الشرح بالعامية',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF4F46E5),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              chart.colloquialExplanation,
                              style: TextStyle(
                                fontSize: 12.6,
                                height: 1.55,
                                color: c.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFFF59E0B).withValues(alpha: 0.16),
                              const Color(0xFFF59E0B).withValues(alpha: 0.06),
                            ],
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                          ),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color:
                                const Color(0xFFF59E0B).withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 16,
                                  color: Color(0xFFD97706),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'بصمة الوزاري المميزة',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFFB45309),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              chart.examSignature,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                height: 1.5,
                                color: c.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildArabicAdabGrid(AppThemeColors c, String subject) {
    final accent = _subjectAccent(subject);
    final poets = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'صيغ الشعراء')
        .toList();
    final meanings = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'معاني الأدب')
        .toList();
    final dates = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'ولادة ووفاة الشعراء')
        .toList();
    final defs = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'تعاريف')
        .toList();
    final defsTopics = {for (final d in defs) d.topic}.length;
    final sims = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'كيف تقرأ متشابهات الأدب')
        .toList();
    final poemsCount = {for (final m in meanings) m.topic}.length;

    return ListView(
      key: const ValueKey('notes_arabic_adab_grid'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text('أقسام $subject'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.14), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.auto_stories_rounded, color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الأدب — $subject',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'اختر القسم الذي تريد مراجعته في الأدب.',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.24,
          children: [
            _GridTileCard(
              title: 'صيغ الشعراء',
              subtitle: '${poets.length} شاعر · دلائل الصيغ الوزارية',
              icon: Icons.person_search_rounded,
              accent: const Color(0xFF2563EB),
              colors: c,
              onTap: () {
                setState(() {
                  _selectedCategory = 'صيغ الشعراء';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'معاني الأدب',
              subtitle: '${meanings.length} معنى · $poemsCount قصائد',
              icon: Icons.menu_book_rounded,
              accent: const Color(0xFFE11D48),
              colors: c,
              onTap: () {
                setState(() {
                  _selectedCategory = 'معاني الأدب';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'ولادة ووفاة الشعراء',
              subtitle: '${dates.length} شاعر وأديب',
              icon: Icons.cake_rounded,
              accent: const Color(0xFFF59E0B),
              colors: c,
              onTap: () {
                setState(() {
                  _selectedCategory = 'ولادة ووفاة الشعراء';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'ملخص الشعراء',
              subtitle: '${kArabicPoetsSummary2027.length} شاعر · مخطط ذهني',
              icon: Icons.hub_rounded,
              accent: const Color(0xFF7C3AED),
              colors: c,
              onTap: () {
                setState(() {
                  _selectedCategory = 'ملخص الشعراء';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'قصائد الأدب',
              subtitle: '${kArabicPoems2027.length} قصائد · وزن وقافية',
              icon: Icons.format_quote_rounded,
              accent: const Color(0xFF0F766E),
              colors: c,
              onTap: () {
                setState(() {
                  _selectedCategory = 'قصائد الأدب';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'تعاريف الأدب',
              subtitle: '${defs.length} تعريف · $defsTopics محاور',
              icon: Icons.menu_book_rounded,
              accent: const Color(0xFF2563EB),
              colors: c,
              onTap: () {
                setState(() {
                  _selectedCategory = 'تعاريف';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'كيف تقرأ متشابهات الأدب',
              subtitle: '${sims.length} مجموعة متشابهات',
              icon: Icons.compare_rounded,
              accent: const Color(0xFF9333EA),
              colors: c,
              onTap: () {
                setState(() {
                  _selectedCategory = 'كيف تقرأ متشابهات الأدب';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPoetsMindMapSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF7C3AED);
    final q = _searchCtrl.text.trim().toLowerCase();

    final countries = <String>[
      'الكل',
      ...{for (final p in kArabicPoetsSummary2027) p.country},
    ];
    final effectiveCountry =
        countries.contains(_selectedTopic) ? _selectedTopic : 'الكل';

    final items = kArabicPoetsSummary2027
        .where((p) => effectiveCountry == 'الكل' || p.country == effectiveCountry)
        .where((p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.country.toLowerCase().contains(q) ||
          (p.school?.toLowerCase().contains(q) ?? false) ||
          (p.poetTrait?.toLowerCase().contains(q) ?? false) ||
          (p.workTitle?.toLowerCase().contains(q) ?? false) ||
          (p.workTrait?.toLowerCase().contains(q) ?? false) ||
          p.works.any((w) => w.toLowerCase().contains(q));
    }).toList();

    final done = items
        .where((p) => _masteredTitles.contains('اللغة العربية|${p.id}'))
        .length;
    final ratio = items.isEmpty ? 0.0 : done / items.length;

    return ListView(
      key: const ValueKey('notes_arabic_poets_mindmap'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = 'الأدب';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('الأدب'),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  if (_expandedMindMapIds.length >= items.length) {
                    _expandedMindMapIds.clear();
                  } else {
                    _expandedMindMapIds.addAll(items.map((e) => e.id));
                  }
                });
              },
              icon: Icon(
                _expandedMindMapIds.length >= items.length
                    ? Icons.unfold_less_rounded
                    : Icons.unfold_more_rounded,
                size: 18,
                color: accent,
              ),
              label: Text(
                _expandedMindMapIds.length >= items.length
                    ? 'طي الكل'
                    : 'توسيع الكل',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.16), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.32)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.hub_rounded, color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ملخص الشعراء — مخطط ذهني',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${items.length} شاعر وأديب مرتبون كمخططات ذهنية تفاعلية.',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث باسم الشاعر، المدرسة، القصيدة، أو المؤلفات...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: q.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: countries.map((country) {
              final active = effectiveCountry == country;
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text(
                    country == 'الكل' ? 'كل البلدان' : country,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedTopic = country),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.emoji_events_rounded, size: 18, color: c.ok),
                  const SizedBox(width: 6),
                  Text(
                    'إنجازك: $done / ${items.length}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: c.text,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${(ratio * 100).round()}%',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: c.ok,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: ratio),
                  duration: const Duration(milliseconds: 350),
                  builder: (_, v, __) => LinearProgressIndicator(
                    value: v,
                    minHeight: 7,
                    backgroundColor: c.border.withValues(alpha: 0.45),
                    valueColor: AlwaysStoppedAnimation<Color>(c.ok),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'لا توجد نتائج مطابقة للبحث في ملخص الشعراء.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 13),
              ),
            ),
          )
        else
          ...items.map((poet) {
            final expanded = _expandedMindMapIds.contains(poet.id);
            final key = 'اللغة العربية|${poet.id}';
            final mastered = _masteredTitles.contains(key);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: mastered
                      ? c.ok.withValues(alpha: 0.55)
                      : expanded
                          ? accent.withValues(alpha: 0.45)
                          : c.border,
                  width: expanded ? 1.4 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      setState(() {
                        if (expanded) {
                          _expandedMindMapIds.remove(poet.id);
                        } else {
                          _expandedMindMapIds.add(poet.id);
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  accent,
                                  accent.withValues(alpha: 0.72),
                                ],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.hub_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  poet.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15.5,
                                    color: c.text,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    _MindMapPill(
                                      label: poet.lifespan,
                                      color: accent,
                                    ),
                                    _MindMapPill(
                                      label: poet.country,
                                      color: const Color(0xFF059669),
                                    ),
                                    _MindMapPill(
                                      label: poet.bookRef,
                                      color: const Color(0xFF0284C7),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: c.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: expanded
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Divider(color: c.border, height: 12),
                                const SizedBox(height: 4),
                                _MindMapBranch(
                                  colors: c,
                                  accent: const Color(0xFFF59E0B),
                                  icon: Icons.event_note_rounded,
                                  title: 'الولادة والوفاة',
                                  body: poet.death == null
                                      ? poet.birth
                                      : '${poet.birth}\n${poet.death}',
                                ),
                                if (poet.school != null)
                                  _MindMapBranch(
                                    colors: c,
                                    accent: const Color(0xFF8B5CF6),
                                    icon: Icons.account_balance_rounded,
                                    title: 'المدرسة التي ينتمي إليها',
                                    body: poet.school!,
                                  ),
                                if (poet.poetTrait != null)
                                  _MindMapBranch(
                                    colors: c,
                                    accent: const Color(0xFF2563EB),
                                    icon: Icons.auto_awesome_rounded,
                                    title: poet.poetTraitLabel ?? 'ميزة الشاعر',
                                    body: poet.poetTrait!,
                                  ),
                                if (poet.workTitle != null ||
                                    poet.workTrait != null)
                                  _MindMapBranch(
                                    colors: c,
                                    accent: const Color(0xFF10B981),
                                    icon: Icons.edit_note_rounded,
                                    title: poet.workTitle != null
                                        ? '${poet.workTitleLabel ?? 'العمل الأدبي'}: ${poet.workTitle}'
                                        : (poet.workTraitLabel ?? 'العمل الأدبي'),
                                    body: [
                                      if (poet.genre != null) poet.genre!,
                                      if (poet.workTrait != null)
                                        '${poet.workTraitLabel ?? 'الميزة'}: ${poet.workTrait!}',
                                    ].join('\n'),
                                  ),
                                if (poet.works.isNotEmpty)
                                  _MindMapBranch(
                                    colors: c,
                                    accent: const Color(0xFFE11D48),
                                    icon: Icons.library_books_rounded,
                                    title: 'مؤلفاته',
                                    body: poet.works
                                        .map((w) => '• $w')
                                        .join('\n'),
                                    isLast: true,
                                  ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () {
                                          setState(() {
                                            if (mastered) {
                                              _masteredTitles.remove(key);
                                            } else {
                                              _masteredTitles.add(key);
                                            }
                                          });
                                        },
                                        icon: Icon(
                                          mastered
                                              ? Icons.check_circle_rounded
                                              : Icons.check_circle_outline_rounded,
                                          size: 18,
                                          color: mastered ? c.ok : accent,
                                        ),
                                        label: Text(
                                          mastered ? 'تم الإتقان ✓' : 'فهمتها ✓',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: mastered ? c.ok : accent,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      tooltip: 'نسخ المخطط الذهني',
                                      onPressed: () {
                                        final buf = StringBuffer()
                                          ..writeln('${poet.name} (${poet.lifespan}) - ${poet.country} [${poet.bookRef}]')
                                          ..writeln('• الولادة: ${poet.birth}');
                                        if (poet.death != null) {
                                          buf.writeln('• الوفاة: ${poet.death}');
                                        }
                                        if (poet.school != null) {
                                          buf.writeln('• المدرسة: ${poet.school}');
                                        }
                                        if (poet.poetTrait != null) {
                                          buf.writeln('• ${poet.poetTraitLabel ?? 'ميزة الشاعر'}: ${poet.poetTrait}');
                                        }
                                        if (poet.workTitle != null) {
                                          buf.writeln('• ${poet.workTitleLabel ?? 'العمل'}: ${poet.workTitle}');
                                        }
                                        if (poet.genre != null) {
                                          buf.writeln('• ${poet.genre}');
                                        }
                                        if (poet.workTrait != null) {
                                          buf.writeln('• ${poet.workTraitLabel ?? 'ميزة العمل'}: ${poet.workTrait}');
                                        }
                                        if (poet.works.isNotEmpty) {
                                          buf.writeln('• مؤلفاته: ${poet.works.join(' | ')}');
                                        }
                                        Clipboard.setData(
                                          ClipboardData(text: buf.toString()),
                                        );
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('تم نسخ المخطط الذهني للشاعر'),
                                            duration: Duration(milliseconds: 900),
                                          ),
                                        );
                                      },
                                      icon: Icon(Icons.copy_rounded,
                                          size: 18, color: c.muted),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildArabicPoemsSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF0F766E);
    final q = _searchCtrl.text.trim().toLowerCase();

    final styles = <String>[
      'الكل',
      ...{for (final p in kArabicPoems2027) p.style},
    ];
    final effectiveStyle =
        styles.contains(_selectedTopic) ? _selectedTopic : 'الكل';

    final items = kArabicPoems2027
        .where((p) => effectiveStyle == 'الكل' || p.style == effectiveStyle)
        .where((p) {
      if (q.isEmpty) return true;
      return p.title.toLowerCase().contains(q) ||
          p.poet.toLowerCase().contains(q) ||
          p.style.toLowerCase().contains(q) ||
          p.lines.any((l) =>
              l.sadr.toLowerCase().contains(q) ||
              (l.ajuz?.toLowerCase().contains(q) ?? false));
    }).toList();

    final done = items
        .where((p) => _masteredTitles.contains('اللغة العربية|${p.id}'))
        .length;
    final ratio = items.isEmpty ? 0.0 : done / items.length;

    return ListView(
      key: const ValueKey('notes_arabic_poems'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = 'الأدب';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('الأدب'),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  if (_expandedPoemIds.length >= items.length) {
                    _expandedPoemIds.clear();
                  } else {
                    _expandedPoemIds.addAll(items.map((e) => e.id));
                  }
                });
              },
              icon: Icon(
                _expandedPoemIds.length >= items.length
                    ? Icons.unfold_less_rounded
                    : Icons.unfold_more_rounded,
                size: 18,
                color: accent,
              ),
              label: Text(
                _expandedPoemIds.length >= items.length
                    ? 'طي الكل'
                    : 'توسيع الكل',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.16), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.32)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.format_quote_rounded,
                    color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'قصائد الأدب — وزن وقافية',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${items.length} قصائد بالتشكيل الكامل وتنسيق الأبيات الأصلي.',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث بعنوان القصيدة، الشاعر، أو بيت شعري...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: q.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: styles.map((style) {
              final active = effectiveStyle == style;
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text(
                    style == 'الكل' ? 'كل القصائد' : style,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedTopic = style),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.emoji_events_rounded, size: 18, color: c.ok),
                  const SizedBox(width: 6),
                  Text(
                    'إنجازك: $done / ${items.length}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: c.text,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${(ratio * 100).round()}%',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: c.ok,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: ratio),
                  duration: const Duration(milliseconds: 350),
                  builder: (_, v, __) => LinearProgressIndicator(
                    value: v,
                    minHeight: 7,
                    backgroundColor: c.border.withValues(alpha: 0.45),
                    valueColor: AlwaysStoppedAnimation<Color>(c.ok),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'لا توجد قصائد مطابقة للبحث.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 13),
              ),
            ),
          )
        else
          ...items.map((poem) {
            final expanded = _expandedPoemIds.contains(poem.id);
            final key = 'اللغة العربية|${poem.id}';
            final mastered = _masteredTitles.contains(key);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: mastered
                      ? c.ok.withValues(alpha: 0.55)
                      : expanded
                          ? accent.withValues(alpha: 0.45)
                          : c.border,
                  width: expanded ? 1.4 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      setState(() {
                        if (expanded) {
                          _expandedPoemIds.remove(poem.id);
                        } else {
                          _expandedPoemIds.add(poem.id);
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.menu_book_rounded,
                              color: accent,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  poem.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                    color: c.text,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    _MindMapPill(
                                      label: poem.poet,
                                      color: accent,
                                    ),
                                    _MindMapPill(
                                      label: poem.style,
                                      color: const Color(0xFF7C3AED),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: c.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: expanded
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Divider(color: c.border, height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.045),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: accent.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: poem.lines.map((line) {
                                      if (line.sadr == '**** ****') {
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          child: Text(
                                            '✦   ✦   ✦   ✦',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: accent,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        );
                                      }
                                      if (line.ajuz != null) {
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 5,
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  line.sadr,
                                                  textAlign: TextAlign.start,
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    height: 1.65,
                                                    fontWeight: FontWeight.w700,
                                                    color: c.text,
                                                  ),
                                                ),
                                              ),
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 4,
                                                ),
                                                child: Text(
                                                  '✦',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: accent.withValues(
                                                      alpha: 0.65,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  line.ajuz!,
                                                  textAlign: TextAlign.end,
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    height: 1.65,
                                                    fontWeight: FontWeight.w700,
                                                    color: c.text,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }
                                      final isStanzaNum =
                                          line.sadr == '(١)' ||
                                              line.sadr == '(٢)';
                                      return Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: isStanzaNum ? 6 : 3.5,
                                        ),
                                        child: Text(
                                          line.sadr,
                                          textAlign: isStanzaNum
                                              ? TextAlign.center
                                              : TextAlign.start,
                                          style: TextStyle(
                                            fontSize: isStanzaNum ? 14 : 13.5,
                                            height: 1.7,
                                            fontWeight: isStanzaNum
                                                ? FontWeight.w900
                                                : FontWeight.w700,
                                            color:
                                                isStanzaNum ? accent : c.text,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () {
                                          setState(() {
                                            if (mastered) {
                                              _masteredTitles.remove(key);
                                            } else {
                                              _masteredTitles.add(key);
                                            }
                                          });
                                        },
                                        icon: Icon(
                                          mastered
                                              ? Icons.check_circle_rounded
                                              : Icons.check_circle_outline_rounded,
                                          size: 18,
                                          color: mastered ? c.ok : accent,
                                        ),
                                        label: Text(
                                          mastered ? 'تم الإتقان ✓' : 'حفظتها ✓',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: mastered ? c.ok : accent,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      tooltip: 'نسخ القصيدة',
                                      onPressed: () {
                                        final buf = StringBuffer()
                                          ..writeln('${poem.title} — ${poem.poet}');
                                        for (final l in poem.lines) {
                                          buf.writeln(
                                            l.ajuz != null
                                                ? '${l.sadr}   ***   ${l.ajuz}'
                                                : l.sadr,
                                          );
                                        }
                                        Clipboard.setData(
                                          ClipboardData(text: buf.toString()),
                                        );
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('تم نسخ القصيدة بالتشكيل'),
                                            duration: Duration(milliseconds: 900),
                                          ),
                                        );
                                      },
                                      icon: Icon(Icons.copy_rounded,
                                          size: 18, color: c.muted),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  // ─── المستوى 3: محتوى القسم المختار مع فلتر الفصول ───
  Widget _buildSectionContent(
    AppThemeColors c,
    String subject,
    String category,
  ) {
    if (subject == 'الأحياء' && category == 'المقارنات') {
      return _buildComparisonsSection(c, subject);
    }
    if (subject == 'الأحياء' && category == 'التلفزيون التربوي') {
      return _buildEduTvSection(c, subject);
    }
    if (subject == 'الأحياء' && category == 'ما منشأ') {
      return _buildBiologyOriginSection(c, subject);
    }
    if (subject == 'الأحياء' && category == 'الموقع والوظيفة') {
      return _buildBiologyLocationFunctionSection(c, subject);
    }
    if (subject == 'الأحياء' && category == 'فراغات الأحياء') {
      return _buildBiologyBlanksSection(c, subject);
    }
    if (subject == 'الأحياء' && category == 'مسائل وأفكار الوراثة') {
      return _buildBiologyGeneticsSection(c, subject);
    }
    if (subject == 'اللغة العربية' && category == 'الأدب') {
      return _buildArabicAdabGrid(c, subject);
    }
    if (subject == 'اللغة العربية' && category == 'ملخص الشعراء') {
      return _buildPoetsMindMapSection(c, subject);
    }
    if (subject == 'اللغة العربية' && category == 'قصائد الأدب') {
      return _buildArabicPoemsSection(c, subject);
    }
    if (subject == 'اللغة العربية' && category == 'القواعد') {
      return _buildArabicQawaidGrid(c, subject);
    }
    if (subject == 'اللغة العربية' && category == 'مخططات القواعد') {
      return _buildGrammarChartsSection(c, subject);
    }
    if (subject == 'اللغة الإنكليزية' && category == 'القطع الاستيعابية') {
      return _buildEnglishPassagesSection(c, subject);
    }
    if (subject == 'اللغة الإنكليزية' && category == 'القطعة الخارجية') {
      return _buildEnglishUnseenSection(c, subject);
    }
    if (subject == 'اللغة الإنكليزية' && category == 'الإملاءات') {
      return _buildEnglishSpellingSection(c, subject);
    }
    if (subject == 'اللغة الإنكليزية' && category == 'التوصيلات') {
      return _buildEnglishMatchingSection(c, subject);
    }
    if (subject == 'اللغة الإنكليزية' && category == 'تصاريف الأفعال') {
      return _buildEnglishVerbsSection(c, subject);
    }
    if (subject == 'الرياضيات' && category == 'قوانين الرياضيات') {
      return _buildMathLawsSection(c, subject);
    }
    if (subject == 'الفيزياء' && category == 'قوانين الفيزياء') {
      return _buildPhysicsLawsSection(c, subject);
    }
    final q = _searchCtrl.text.trim().toLowerCase();
    final accent = _subjectAccent(subject);
    final effectiveCategory =
        (subject == 'اللغة العربية' &&
                (category == 'القواعد' || category == 'ملاحظات القواعد'))
            ? 'ملاحظات مهمة'
            : category;

    final baseSubjectNotes = kSubjectNotes2027
        .where((n) => n.subject == subject)
        .where((n) => effectiveCategory == 'الكل' || n.category == effectiveCategory)
        .toList();

    final availableTopics = <String>[
      'الكل',
      ...{for (final n in baseSubjectNotes) n.topic},
    ];
    final effectiveTopic =
        availableTopics.contains(_selectedTopic) ? _selectedTopic : 'الكل';

    final subjectNotes = baseSubjectNotes
        .where((n) => effectiveTopic == 'الكل' || n.topic == effectiveTopic)
        .where((n) {
      if (q.isEmpty) return true;
      return n.title.toLowerCase().contains(q) ||
          n.topic.toLowerCase().contains(q) ||
          n.content.toLowerCase().contains(q) ||
          n.example.toLowerCase().contains(q);
    }).toList();

    final sectionTitle = category == 'الكل'
        ? 'كل أقسام $subject'
        : _sectionSpecs
            .firstWhere(
              (s) => s.category == category,
              orElse: () => _sectionSpecs.first,
            )
            .titleBuilder(subject);

    return ListView(
      key: ValueKey('notes_content_${subject}_$category'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text('أقسام $subject'),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'تصدير PDF للطباعة',
              onPressed: subjectNotes.isEmpty
                  ? null
                  : () => StudyPdfService.printSubjectNotes(
                        '$subject — $sectionTitle',
                        subjectNotes,
                      ),
              icon: Icon(Icons.picture_as_pdf_rounded, color: accent),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.14), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(_subjectIcon(subject), color: accent, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sectionTitle,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${baseSubjectNotes.length} عنصر جاهز للمراجعة',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في $sectionTitle…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),
        if (availableTopics.length > 2) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: availableTopics.map((topic) {
                final active = effectiveTopic == topic;
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    label: Text(
                      topic == 'الكل' ? 'كل الفصول' : topic,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: active,
                    onSelected: (_) => setState(() => _selectedTopic = topic),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (subjectNotes.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(Icons.auto_stories_rounded, size: 36, color: c.muted),
                  const SizedBox(height: 8),
                  Text(
                    baseSubjectNotes.isEmpty
                        ? (_sectionSpecs
                            .where((s) => s.category == category)
                            .map((s) => s.emptyHint)
                            .firstOrNull ??
                            'لا توجد عناصر مضافة في هذا القسم بعد.')
                        : 'لا توجد نتائج مطابقة للبحث في $sectionTitle.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted, fontSize: 13),
                  ),
                ],
              ),
            ),
          )
        else ...[
          Builder(builder: (_) {
            final done = subjectNotes
                .where((n) => _masteredTitles.contains('${n.subject}|${n.id}'))
                .length;
            final ratio =
                subjectNotes.isEmpty ? 0.0 : done / subjectNotes.length;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.emoji_events_rounded,
                          size: 18, color: c.ok),
                      const SizedBox(width: 6),
                      Text(
                        'إنجازك: $done / ${subjectNotes.length}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: c.text,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${(ratio * 100).round()}%',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: c.ok,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: ratio),
                      duration: const Duration(milliseconds: 350),
                      builder: (_, v, __) => LinearProgressIndicator(
                        value: v,
                        minHeight: 7,
                        backgroundColor: c.border.withValues(alpha: 0.45),
                        valueColor: AlwaysStoppedAnimation<Color>(c.ok),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          if (category == 'المجموعات الكروموسومية')
            ..._buildChromosomesTableGroups(c, subjectNotes)
          else
            ...subjectNotes.map((note) {
            final key = '${note.subject}|${note.id}';
            final mastered = _masteredTitles.contains(key);
            return _NoteCard(
              note: note,
              colors: c,
              accent: accent,
              tone: _categoryTone(note.category),
              mastered: mastered,
              onToggleMastered: () {
                setState(() {
                  if (mastered) {
                    _masteredTitles.remove(key);
                  } else {
                    _masteredTitles.add(key);
                  }
                });
              },
            );
          }),
        ],
      ],
    );
  }

  Widget _buildEduTvSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF06B6D4);
    final q = _searchCtrl.text.trim().toLowerCase();

    final availableChapters = <String>[
      'الكل',
      ...{for (final e in kBiologyEduTv2027) e.chapter},
    ];
    final effectiveChapter =
        availableChapters.contains(_selectedTopic) ? _selectedTopic : 'الكل';

    final availableTypes = <String>[
      'الكل',
      ...{for (final e in kBiologyEduTv2027) e.type},
    ];
    final effectiveType =
        availableTypes.contains(_selectedEduTvType) ? _selectedEduTvType : 'الكل';

    final items = kBiologyEduTv2027
        .where((e) => effectiveChapter == 'الكل' || e.chapter == effectiveChapter)
        .where((e) => effectiveType == 'الكل' || e.type == effectiveType)
        .where((e) {
      if (q.isEmpty) return true;
      return e.question.toLowerCase().contains(q) ||
          e.answer.toLowerCase().contains(q) ||
          e.week.toLowerCase().contains(q) ||
          e.chapter.toLowerCase().contains(q) ||
          e.type.toLowerCase().contains(q) ||
          e.tableRows.any((r) => r.any((cell) => cell.toLowerCase().contains(q)));
    }).toList();

    final done =
        items.where((e) => _masteredTitles.contains('edutv|${e.id}')).length;
    final ratio = items.isEmpty ? 0.0 : done / items.length;

    return ListView(
      key: const ValueKey('notes_content_biology_edutv'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _selectedTopic = 'الكل';
                  _selectedEduTvType = 'الكل';
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text('أقسام $subject'),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Text(
                '${items.length} سؤال',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                accent.withValues(alpha: 0.18),
                const Color(0xFF0EA5E9).withValues(alpha: 0.06),
                c.surface,
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.live_tv_rounded, color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'التلفزيون التربوي — الأحياء',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'الأسئلة والحلول النموذجية الكاملة · اضغط على أي سؤال لفتح الحل في نافذة منبثقة',
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في أسئلة وحلول التلفزيون التربوي...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: q.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: availableChapters.map((chapter) {
              final active = effectiveChapter == chapter;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(
                    chapter == 'الكل' ? 'كل الفصول' : chapter,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedTopic = chapter),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: availableTypes.map((type) {
              final active = effectiveType == type;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(
                    type == 'الكل' ? 'كل الأنواع' : type,
                    style: const TextStyle(fontSize: 11),
                  ),
                  selected: active,
                  selectedColor: accent.withValues(alpha: 0.22),
                  onSelected: (_) => setState(() => _selectedEduTvType = type),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.emoji_events_rounded, size: 18, color: c.ok),
                    const SizedBox(width: 6),
                    Text(
                      'إنجازك: $done / ${items.length}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${(ratio * 100).round()}%',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: c.ok,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: ratio),
                    duration: const Duration(milliseconds: 350),
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 7,
                      backgroundColor: c.border.withValues(alpha: 0.45),
                      valueColor: AlwaysStoppedAnimation<Color>(c.ok),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'لا توجد أسئلة مطابقة للبحث.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 13),
              ),
            ),
          )
        else
          ...List.generate(items.length, (idx) {
            final item = items[idx];
            final mastered = _masteredTitles.contains('edutv|${item.id}');
            return _buildEduTvQuestionCard(c, accent, items, idx, mastered);
          }),
      ],
    );
  }

  Widget _buildEduTvQuestionCard(
    AppThemeColors c,
    Color accent,
    List<BiologyEduTvItem> items,
    int index,
    bool mastered,
  ) {
    final item = items[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: mastered ? c.ok.withValues(alpha: 0.55) : c.border,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showEduTvPopup(c, accent, items, index),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.week,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: c.muted.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.type,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                      ),
                    ),
                  ),
                  if (item.hasTable) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.table_chart_rounded,
                              size: 12, color: Color(0xFF8B5CF6)),
                          SizedBox(width: 3),
                          Text(
                            'جدول',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF8B5CF6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: mastered ? 'إلغاء الإتقان' : 'تم الحفظ',
                    onPressed: () {
                      setState(() {
                        final key = 'edutv|${item.id}';
                        if (mastered) {
                          _masteredTitles.remove(key);
                        } else {
                          _masteredTitles.add(key);
                        }
                      });
                    },
                    icon: Icon(
                      mastered
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 20,
                      color: mastered ? c.ok : c.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                item.question,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  height: 1.5,
                  color: c.text,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.chapter,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'عرض الجواب',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF06B6D4),
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.open_in_new_rounded,
                            size: 13, color: Color(0xFF06B6D4)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEduTvPopup(
    AppThemeColors c,
    Color accent,
    List<BiologyEduTvItem> items,
    int initialIndex,
  ) {
    var currentIndex = initialIndex;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            final item = items[currentIndex];
            final key = 'edutv|${item.id}';
            final mastered = _masteredTitles.contains(key);

            return DraggableScrollableSheet(
              initialChildSize: 0.84,
              minChildSize: 0.55,
              maxChildSize: 0.95,
              expand: false,
              builder: (_, scrollCtrl) {
                return Container(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28)),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      // مقبض السحب + ترويسة عصرية
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              accent.withValues(alpha: 0.22),
                              accent.withValues(alpha: 0.06),
                            ],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          border: Border(
                            bottom: BorderSide(
                                color: accent.withValues(alpha: 0.22)),
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 42,
                              height: 4,
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: c.muted.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(Icons.live_tv_rounded,
                                      size: 20, color: accent),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${item.week} · ${item.type}',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w900,
                                          color: c.text,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${item.chapter} (${currentIndex + 1} / ${items.length})',
                                        style: TextStyle(
                                            fontSize: 11.5, color: c.muted),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => Navigator.of(sheetCtx).pop(),
                                  icon: Icon(Icons.close_rounded, color: c.muted),
                                  tooltip: 'إغلاق',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // المحتوى القابل للتمرير
                      Expanded(
                        child: ListView(
                          controller: scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                          children: [
                            // بطاقة السؤال
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                    color: accent.withValues(alpha: 0.28)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.help_outline_rounded,
                                          size: 16, color: accent),
                                      const SizedBox(width: 6),
                                      Text(
                                        'السؤال',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          color: accent,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  SelectableText(
                                    item.question,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      height: 1.65,
                                      color: c.text,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            // بطاقة الجواب النموذجي
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: c.ok.withValues(alpha: 0.07),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                    color: c.ok.withValues(alpha: 0.28)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.verified_rounded,
                                          size: 16, color: c.ok),
                                      const SizedBox(width: 6),
                                      Text(
                                        'الجواب النموذجي',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          color: c.ok,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  SelectableText(
                                    item.answer,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.75,
                                      color: c.text,
                                    ),
                                  ),
                                  if (item.hasTable) ...[
                                    const SizedBox(height: 12),
                                    SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: c.surface,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                              color: accent.withValues(
                                                  alpha: 0.3)),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: Table(
                                          defaultColumnWidth:
                                              const IntrinsicColumnWidth(),
                                          border: TableBorder.symmetric(
                                            inside: BorderSide(
                                              color: c.border
                                                  .withValues(alpha: 0.7),
                                            ),
                                          ),
                                          children: [
                                            TableRow(
                                              decoration: BoxDecoration(
                                                color: accent.withValues(
                                                    alpha: 0.16),
                                              ),
                                              children: item.tableHeaders
                                                  .map(
                                                    (h) => Padding(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                              horizontal: 12,
                                                              vertical: 10),
                                                      child: Text(
                                                        h,
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w900,
                                                          color: c.text,
                                                        ),
                                                      ),
                                                    ),
                                                  )
                                                  .toList(),
                                            ),
                                            ...item.tableRows.asMap().entries.map(
                                              (rowEntry) {
                                                final isEven =
                                                    rowEntry.key.isEven;
                                                return TableRow(
                                                  decoration: BoxDecoration(
                                                    color: isEven
                                                        ? c.surface
                                                        : accent.withValues(
                                                            alpha: 0.04),
                                                  ),
                                                  children: rowEntry.value
                                                      .map(
                                                        (cell) => ConstrainedBox(
                                                          constraints:
                                                              const BoxConstraints(
                                                                  maxWidth:
                                                                      220),
                                                          child: Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        12,
                                                                    vertical:
                                                                        9),
                                                            child: SelectableText(
                                                              cell,
                                                              style: TextStyle(
                                                                fontSize: 12.5,
                                                                height: 1.55,
                                                                color: c.text,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      )
                                                      .toList(),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // شريط التحكم السفلي
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
                        decoration: BoxDecoration(
                          color: c.surface,
                          border: Border(
                            top: BorderSide(color: c.border),
                          ),
                        ),
                        child: SafeArea(
                          top: false,
                          child: Row(
                            children: [
                              IconButton.outlined(
                                onPressed: currentIndex > 0
                                    ? () => setModalState(() => currentIndex--)
                                    : null,
                                icon: const Icon(Icons.chevron_right_rounded),
                                tooltip: 'السابق',
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    final tableTxt = item.hasTable
                                        ? '\n\n${item.tableHeaders.join(' | ')}\n' +
                                            item.tableRows
                                                .map((r) => r.join(' | '))
                                                .join('\n')
                                        : '';
                                    Clipboard.setData(ClipboardData(
                                      text:
                                          '${item.question}\n\n${item.answer}$tableTxt',
                                    ));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('تم نسخ السؤال والجواب'),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  icon:
                                      const Icon(Icons.copy_rounded, size: 16),
                                  label: const Text('نسخ',
                                      style: TextStyle(fontSize: 12)),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor:
                                        mastered ? c.ok : accent,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      if (mastered) {
                                        _masteredTitles.remove(key);
                                      } else {
                                        _masteredTitles.add(key);
                                      }
                                    });
                                    setModalState(() {});
                                  },
                                  icon: Icon(
                                    mastered
                                        ? Icons.check_circle_rounded
                                        : Icons.check_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    mastered ? 'متقن' : 'تم الحفظ',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              IconButton.outlined(
                                onPressed: currentIndex < items.length - 1
                                    ? () => setModalState(() => currentIndex++)
                                    : null,
                                icon: const Icon(Icons.chevron_left_rounded),
                                tooltip: 'التالي',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }


  // ─── اللغة الإنكليزية: 1) القطع الاستيعابية (نوافذ تفاعلية لكل قطعة) ───
  Widget _buildEnglishPassagesSection(AppThemeColors c, String subject) {
    final accent = const Color(0xFF0EA5E9);
    final q = _searchCtrl.text.trim().toLowerCase();

    if (_selectedPassageId != null) {
      final passage = kEnglishPassages2027.firstWhere(
        (p) => p.id == _selectedPassageId,
        orElse: () => kEnglishPassages2027.first,
      );
      final sections = passage.sections;
      final tabIdx = _selectedPassageTabIndex.clamp(
        0,
        sections.isEmpty ? 0 : sections.length - 1,
      );
      final activeSection = sections.isEmpty ? null : sections[tabIdx];
      final filteredEntries = activeSection == null
          ? const <EnglishPassageEntry>[]
          : activeSection.items.where((e) {
              if (q.isEmpty) return true;
              return e.primaryEn.toLowerCase().contains(q) ||
                  e.primaryAr.toLowerCase().contains(q) ||
                  e.secondaryEn.toLowerCase().contains(q) ||
                  e.secondaryAr.toLowerCase().contains(q) ||
                  e.correct.toLowerCase().contains(q);
            }).toList();

      return ListView(
        key: ValueKey('eng_passage_${passage.id}_$tabIdx'),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedPassageId = null;
                    _selectedPassageTabIndex = 0;
                    _searchCtrl.clear();
                  });
                },
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text('كل القطع'),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${sections.length} نوافذ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [accent.withValues(alpha: 0.16), c.surface],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: accent.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.article_rounded, color: accent, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    passage.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: c.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // نوافذ النقاط داخل القطعة
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(sections.length, (i) {
                final sec = sections[i];
                final selected = i == tabIdx;
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _selectedPassageTabIndex = i;
                        _searchCtrl.clear();
                      });
                    },
                    label: Text('${sec.name} (${sec.items.length})'),
                    selectedColor: accent,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: selected ? Colors.white : c.text,
                    ),
                    backgroundColor: c.surface,
                    side: BorderSide(
                      color: selected ? accent : c.border,
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'ابحث داخل ${activeSection?.name ?? "القطعة"}...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    )
                  : null,
              filled: true,
              fillColor: c.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.border),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (filteredEntries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'لا توجد نتائج مطابقة للبحث',
                  style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
                ),
              ),
            )
          else
            ...List.generate(filteredEntries.length, (idx) {
              final entry = filteredEntries[idx];
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            '${idx + 1}',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12.5,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: SelectableText(
                              entry.primaryEn,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                height: 1.45,
                                color: c.text,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (entry.primaryAr.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        entry.primaryAr,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: c.muted,
                        ),
                      ),
                    ],
                    if (entry.isTrue != null) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (entry.isTrue!
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFEF4444))
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            entry.isTrue! ? 'True (صح)' : 'False (خطأ)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: entry.isTrue!
                                  ? const Color(0xFF059669)
                                  : const Color(0xFFDC2626),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (entry.options.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: entry.options.map((opt) {
                            final isCorrect = entry.correct.trim().isNotEmpty &&
                                opt.trim().toLowerCase() ==
                                    entry.correct.trim().toLowerCase();
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isCorrect
                                    ? const Color(0xFF10B981)
                                        .withValues(alpha: 0.14)
                                    : c.bg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isCorrect
                                      ? const Color(0xFF10B981)
                                      : c.border,
                                ),
                              ),
                              child: Text(
                                opt,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: isCorrect
                                      ? FontWeight.w900
                                      : FontWeight.w600,
                                  color: isCorrect
                                      ? const Color(0xFF059669)
                                      : c.text,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                    if (entry.secondaryEn.trim().isNotEmpty ||
                        entry.secondaryAr.trim().isNotEmpty ||
                        (entry.correct.trim().isNotEmpty &&
                            entry.options.isEmpty)) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                                const Color(0xFF10B981).withValues(alpha: 0.28),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (entry.secondaryEn.trim().isNotEmpty)
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: SelectableText(
                                  entry.secondaryEn,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.45,
                                    color: const Color(0xFF059669),
                                  ),
                                ),
                              )
                            else if (entry.correct.trim().isNotEmpty)
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: SelectableText(
                                  entry.correct,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ),
                            if (entry.secondaryAr.trim().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                entry.secondaryAr,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.45,
                                  color: c.text,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      );
    }

    final filteredPassages = kEnglishPassages2027.where((p) {
      if (q.isEmpty) return true;
      return p.title.toLowerCase().contains(q) ||
          p.sections.any((s) => s.name.toLowerCase().contains(q));
    }).toList();

    return ListView(
      key: const ValueKey('eng_passages_list'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('أقسام الإنكليزي'),
            ),
            const Spacer(),
            Text(
              '${filteredPassages.length} قطعة',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث عن قطعة استيعابية...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
            filled: true,
            fillColor: c.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...filteredPassages.map((p) {
          final totalPts = p.sections.fold<int>(0, (s, e) => s + e.items.length);
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.border),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.article_rounded, color: accent),
              ),
              title: Text(
                p.title,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 14.5,
                  color: c.text,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${p.sections.length} نوافذ · $totalPts نقطة',
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ),
              trailing: Icon(Icons.chevron_right_rounded, color: accent),
              onTap: () {
                setState(() {
                  _selectedPassageId = p.id;
                  _selectedPassageTabIndex = 0;
                  _searchCtrl.clear();
                });
              },
            ),
          );
        }),
      ],
    );
  }

  // ─── اللغة الإنكليزية: 2) القطعة الخارجية ───
  Widget _buildEnglishUnseenSection(AppThemeColors c, String subject) {
    final accent = const Color(0xFF8B5CF6);
    final q = _searchCtrl.text.trim().toLowerCase();
    final items = kEnglishUnseen2027.where((s) {
      if (q.isEmpty) return true;
      return s.title.toLowerCase().contains(q) ||
          s.subtitle.toLowerCase().contains(q) ||
          s.summary.toLowerCase().contains(q) ||
          s.bullets.any((b) => b.toLowerCase().contains(q));
    }).toList();

    return ListView(
      key: const ValueKey('eng_unseen'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('أقسام الإنكليزي'),
            ),
            const Spacer(),
            Text(
              '${items.length} أقسام',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في القطعة الخارجية...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
            filled: true,
            fillColor: c.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...items.map((sec) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.find_in_page_rounded,
                        size: 18,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sec.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: c.text,
                            ),
                          ),
                          if (sec.subtitle.trim().isNotEmpty)
                            Text(
                              sec.subtitle,
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (sec.summary.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    sec.summary,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.55,
                      color: c.text,
                    ),
                  ),
                ],
                if (sec.bullets.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ...sec.bullets.map(
                    (b) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '• ',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              b,
                              style: TextStyle(
                                fontSize: 12.8,
                                height: 1.5,
                                color: c.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (sec.tableHeaders.isNotEmpty && sec.tableRows.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _buildStyledMiniTable(
                    c,
                    accent,
                    sec.tableHeaders,
                    sec.tableRows,
                  ),
                ],
                if (sec.examples.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ...sec.examples.map(
                    (ex) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: SelectableText(
                              ex.passage,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.5,
                                color: c.text,
                              ),
                            ),
                          ),
                          if (ex.questions.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            ...ex.questions.map(
                              (qu) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: SelectableText(
                                    qu,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: accent,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }

  // ─── اللغة الإنكليزية: 3) الإملاءات ───
  Widget _buildEnglishSpellingSection(AppThemeColors c, String subject) {
    final accent = const Color(0xFF10B981);
    final q = _searchCtrl.text.trim().toLowerCase();
    final items = kEnglishSpelling2027.where((t) {
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.numberLabel.toLowerCase().contains(q) ||
          t.summary.toLowerCase().contains(q) ||
          t.rules.any((r) => r.toLowerCase().contains(q)) ||
          t.examples.any((e) => e.toLowerCase().contains(q));
    }).toList();

    return ListView(
      key: const ValueKey('eng_spelling'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('أقسام الإنكليزي'),
            ),
            const Spacer(),
            Text(
              '${items.length} مواضيع',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في الإملاءات والبادئات والمرادفات...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
            filled: true,
            fillColor: c.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...items.map((topic) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        topic.numberLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        topic.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: c.text,
                        ),
                      ),
                    ),
                  ],
                ),
                if (topic.summary.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    topic.summary,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: c.text,
                    ),
                  ),
                ],
                if (topic.rules.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ...topic.rules.map(
                    (r) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '• ',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              r,
                              style: TextStyle(
                                fontSize: 12.8,
                                height: 1.48,
                                color: c.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (topic.tables.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ...topic.tables.map((tbl) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (tbl.title.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                tbl.title,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                            ),
                          _buildStyledMiniTable(
                            c,
                            accent,
                            tbl.headers,
                            tbl.rows.map((r) => r.cells).toList(),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
                if (topic.examples.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'أمثلة وزارية:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...topic.examples.map(
                          (ex) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: SelectableText(
                                ex,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.45,
                                  color: c.text,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }

  // ─── اللغة الإنكليزية: 4) التوصيلات ───
  Widget _buildEnglishMatchingSection(AppThemeColors c, String subject) {
    final accent = const Color(0xFFF59E0B);
    final q = _searchCtrl.text.trim().toLowerCase();
    final units = <String>{
      'الكل',
      ...kEnglishMatching2027.map((e) => e.unit),
    }.toList();

    final items = kEnglishMatching2027.where((ex) {
      if (_selectedMatchingUnit != 'الكل' && ex.unit != _selectedMatchingUnit) {
        return false;
      }
      if (q.isEmpty) return true;
      return ex.title.toLowerCase().contains(q) ||
          ex.unit.toLowerCase().contains(q) ||
          (ex.note?.toLowerCase().contains(q) ?? false) ||
          ex.pairs.any(
            (p) =>
                p.left.toLowerCase().contains(q) ||
                p.right.toLowerCase().contains(q) ||
                p.leftAr.toLowerCase().contains(q) ||
                p.rightAr.toLowerCase().contains(q),
          );
    }).toList();

    return ListView(
      key: const ValueKey('eng_matching'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('أقسام الإنكليزي'),
            ),
            const Spacer(),
            Text(
              '${items.length} تمرين',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: units.map((u) {
              final selected = u == _selectedMatchingUnit;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedMatchingUnit = u),
                  label: Text(u),
                  selectedColor: accent,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: selected ? Colors.white : c.text,
                  ),
                  backgroundColor: c.surface,
                  side: BorderSide(color: selected ? accent : c.border),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في التوصيلات...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
            filled: true,
            fillColor: c.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...items.map((ex) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        ex.unit,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        ex.title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: c.text,
                        ),
                      ),
                    ),
                  ],
                ),
                if (ex.note != null && ex.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    ex.note!,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.48,
                      color: c.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                ...List.generate(ex.pairs.length, (idx) {
                  final p = ex.pairs[idx];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 7),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: idx.isEven
                          ? accent.withValues(alpha: 0.05)
                          : c.bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  p.left,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: c.text,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                                color: accent,
                              ),
                            ),
                            Expanded(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  p.right,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (p.leftAr.trim().isNotEmpty ||
                            p.rightAr.trim().isNotEmpty ||
                            (p.combined != null &&
                                p.combined!.trim().isNotEmpty)) ...[
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (p.combined != null &&
                                  p.combined!.trim().isNotEmpty)
                                p.combined!,
                              if (p.leftAr.trim().isNotEmpty ||
                                  p.rightAr.trim().isNotEmpty)
                                '${p.leftAr}${p.leftAr.isNotEmpty && p.rightAr.isNotEmpty ? " — " : ""}${p.rightAr}',
                            ].join(' · '),
                            style: TextStyle(fontSize: 11.8, color: c.muted),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ),
          );
        }),
      ],
    );
  }

  // ─── اللغة الإنكليزية: 5) تصاريف الأفعال (جدول مرتب كما في الملزمة) ───
  Widget _buildEnglishVerbsSection(AppThemeColors c, String subject) {
    final accent = const Color(0xFFEC4899);
    final q = _searchCtrl.text.trim().toLowerCase();
    final verbs = kEnglishVerbs2027.where((v) {
      if (q.isEmpty) return true;
      return v.meaning.toLowerCase().contains(q) ||
          v.infinitive.toLowerCase().contains(q) ||
          v.pastSimple.toLowerCase().contains(q) ||
          v.pastParticiple.toLowerCase().contains(q) ||
          v.index.toString() == q;
    }).toList();

    return ListView(
      key: const ValueKey('eng_verbs'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('أقسام الإنكليزي'),
            ),
            const Spacer(),
            Text(
              '${verbs.length} فعل',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث بالفعل أو المعنى العربي...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
            filled: true,
            fillColor: c.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(
                accent.withValues(alpha: 0.14),
              ),
              columnSpacing: 16,
              horizontalMargin: 12,
              dataRowMinHeight: 40,
              dataRowMaxHeight: 54,
              columns: const [
                DataColumn(
                  label: Text('ت', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
                DataColumn(
                  label: Text(
                    'المعنى Meaning',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'المصدر Infinitive',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'الماضي Past simple',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'التصريف الثالث Past participle',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ],
              rows: List.generate(verbs.length, (idx) {
                final v = verbs[idx];
                return DataRow(
                  color: WidgetStateProperty.all(
                    idx.isOdd ? accent.withValues(alpha: 0.04) : c.surface,
                  ),
                  cells: [
                    DataCell(
                      Text(
                        '${v.index}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        v.meaning,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                    ),
                    DataCell(
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          v.infinitive,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: c.text,
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          v.pastSimple,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          v.pastParticiple,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStyledMiniTable(
    AppThemeColors c,
    Color accent,
    List<String> headers,
    List<List<String>> rows,
  ) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(
            accent.withValues(alpha: 0.12),
          ),
          columnSpacing: 14,
          horizontalMargin: 10,
          dataRowMinHeight: 36,
          dataRowMaxHeight: 60,
          columns: headers
              .map(
                (h) => DataColumn(
                  label: Text(
                    h,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              )
              .toList(),
          rows: List.generate(rows.length, (i) {
            final r = rows[i];
            return DataRow(
              color: WidgetStateProperty.all(
                i.isOdd ? accent.withValues(alpha: 0.04) : c.surface,
              ),
              cells: List.generate(headers.length, (ci) {
                final val = ci < r.length ? r[ci] : '';
                return DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Text(
                      val,
                      style: TextStyle(fontSize: 12, color: c.text),
                    ),
                  ),
                );
              }),
            );
          }),
        ),
      ),
    );
  }

  // ─── الرياضيات: قوانين الرياضيات (القوانين العامة + الفصول 1-6) ───
  Widget _buildMathLawsSection(AppThemeColors c, String subject) {
    final accent = const Color(0xFF0EA5E9);
    final q = _searchCtrl.text.trim().toLowerCase();
    final chapIdx = _selectedMathChapterIndex.clamp(0, kMathLaws2027.length - 1);
    final activeChap = kMathLaws2027[chapIdx];

    final topics = activeChap.topics.where((t) {
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.summary.toLowerCase().contains(q) ||
          t.formulas.any((f) => f.toLowerCase().contains(q)) ||
          t.bullets.any((b) => b.toLowerCase().contains(q)) ||
          t.notes.any((n) => n.toLowerCase().contains(q)) ||
          t.examples.any((e) => e.toLowerCase().contains(q));
    }).toList();

    return ListView(
      key: ValueKey('math_laws_${activeChap.id}'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('أقسام الرياضيات'),
            ),
            const Spacer(),
            Text(
              '${topics.length} موضوع',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(kMathLaws2027.length, (i) {
              final ch = kMathLaws2027[i];
              final selected = i == chapIdx;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      _selectedMathChapterIndex = i;
                      _searchCtrl.clear();
                    });
                  },
                  label: Text(ch.title),
                  selectedColor: accent,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: selected ? Colors.white : c.text,
                  ),
                  backgroundColor: c.surface,
                  side: BorderSide(color: selected ? accent : c.border),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.14), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.28)),
          ),
          child: Row(
            children: [
              Icon(Icons.functions_rounded, color: accent, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeChap.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: c.text,
                      ),
                    ),
                    Text(
                      activeChap.subtitle,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في قوانين ${activeChap.title}...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
            filled: true,
            fillColor: c.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (topics.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'لا توجد نتائج مطابقة للبحث',
                style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
              ),
            ),
          )
        else
          ...topics.map((topic) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    topic.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                  if (topic.summary.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      topic.summary,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: c.text,
                      ),
                    ),
                  ],
                  if (topic.bullets.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ...topic.bullets.map(
                      (b) => Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '• ',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Expanded(
                              child: SelectableText(
                                b,
                                style: TextStyle(
                                  fontSize: 12.8,
                                  height: 1.5,
                                  color: c.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (topic.formulas.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ...topic.formulas.map(
                      (f) => Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFF10B981).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: SelectableText(
                            f,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF065F46),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (topic.tables.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ...topic.tables.map((tbl) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (tbl.title.trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  tbl.title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: accent,
                                  ),
                                ),
                              ),
                            _buildStyledMiniTable(
                              c,
                              accent,
                              tbl.headers,
                              tbl.rows,
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                  if (topic.notes.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'ملاحظات:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFD97706),
                            ),
                          ),
                          const SizedBox(height: 4),
                          ...topic.notes.map(
                            (n) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '• $n',
                                style: TextStyle(
                                  fontSize: 12.4,
                                  height: 1.45,
                                  color: c.text,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (topic.examples.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'أمثلة توضيحية:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: accent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          ...topic.examples.map(
                            (ex) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: SelectableText(
                                ex,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.45,
                                  color: c.text,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }

  // ─── الفيزياء: قوانين الفيزياء (الفصول 1-8) ───
  Widget _buildPhysicsLawsSection(AppThemeColors c, String subject) {
    final accent = const Color(0xFF0EA5E9);
    final q = _searchCtrl.text.trim().toLowerCase();
    final chapIdx =
        _selectedPhysicsChapterIndex.clamp(0, kPhysicsLaws2027.length - 1);
    final activeChap = kPhysicsLaws2027[chapIdx];

    final topics = activeChap.topics.where((t) {
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.summary.toLowerCase().contains(q) ||
          t.formulas.any((f) => f.toLowerCase().contains(q)) ||
          t.symbols.any((s) => s.toLowerCase().contains(q)) ||
          t.steps.any((s) => s.toLowerCase().contains(q)) ||
          t.notes.any((n) => n.toLowerCase().contains(q));
    }).toList();

    return ListView(
      key: ValueKey('phy_laws_${activeChap.id}'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                  _searchCtrl.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('أقسام الفيزياء'),
            ),
            const Spacer(),
            Text(
              '${topics.length} موضوع',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(kPhysicsLaws2027.length, (i) {
              final ch = kPhysicsLaws2027[i];
              final selected = i == chapIdx;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      _selectedPhysicsChapterIndex = i;
                      _searchCtrl.clear();
                    });
                  },
                  label: Text(ch.title),
                  selectedColor: accent,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: selected ? Colors.white : c.text,
                  ),
                  backgroundColor: c.surface,
                  side: BorderSide(color: selected ? accent : c.border),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.14), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.28)),
          ),
          child: Row(
            children: [
              Icon(Icons.bolt_rounded, color: accent, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeChap.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: c.text,
                      ),
                    ),
                    Text(
                      activeChap.subtitle,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في قوانين ${activeChap.title}...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
            filled: true,
            fillColor: c.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.border),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (topics.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'لا توجد نتائج مطابقة للبحث',
                style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
              ),
            ),
          )
        else
          ...topics.map((topic) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    topic.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                  if (topic.summary.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      topic.summary,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: c.text,
                      ),
                    ),
                  ],
                  if (topic.formulas.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ...topic.formulas.map(
                      (f) => Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFF10B981).withValues(alpha: 0.3),
                          ),
                        ),
                        child: SelectableText(
                          f,
                          style: const TextStyle(
                            fontSize: 13.2,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (topic.steps.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    ...topic.steps.map(
                      (st) => Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: SelectableText(
                          st,
                          style: TextStyle(
                            fontSize: 12.8,
                            height: 1.5,
                            color: c.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (topic.symbols.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'الرموز والوحدات:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: accent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          ...topic.symbols.map(
                            (sym) => Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: SelectableText(
                                '• $sym',
                                style: TextStyle(
                                  fontSize: 12.4,
                                  height: 1.45,
                                  color: c.text,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (topic.notes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'انتباه / ملاحظات:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFD97706),
                            ),
                          ),
                          const SizedBox(height: 4),
                          ...topic.notes.map(
                            (n) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '• $n',
                                style: TextStyle(
                                  fontSize: 12.4,
                                  height: 1.45,
                                  color: c.text,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildBiologySignatureBanner(
    AppThemeColors c, {
    required String title,
    required String body,
    required Color accent,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFFEF3C7).withValues(alpha: 0.72),
            accent.withValues(alpha: 0.08),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFFD97706),
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: Color(0xFFB45309),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 12.2,
                    height: 1.5,
                    color: c.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBiologyOriginSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF10B981);
    final chapters = <String>[
      'الكل',
      ...{for (final o in kBiologyOrigins2027) o.chapter},
    ];
    final effectiveTopic =
        chapters.contains(_selectedTopic) ? _selectedTopic : 'الكل';
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = kBiologyOrigins2027.where((item) {
      if (effectiveTopic != 'الكل' && item.chapter != effectiveTopic) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.structure.toLowerCase().contains(q) ||
          item.origin.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _buildBiologySignatureBanner(
          c,
          title: 'بصمة الأحياء — ما منشأ ✨',
          body: kBiologyOriginSignature,
          accent: accent,
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'ابحث باسم التركيب أو المنشأ…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilterChip(
              selected: _hideBioOrigins,
              label: Text(_hideBioOrigins ? 'إظهار المنشأ' : 'وضع الاختبار'),
              avatar: Icon(
                _hideBioOrigins ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                size: 17,
                color: _hideBioOrigins ? Colors.white : accent,
              ),
              selectedColor: accent,
              labelStyle: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: _hideBioOrigins ? Colors.white : accent,
              ),
              onSelected: (v) {
                setState(() {
                  _hideBioOrigins = v;
                  _revealedBioIds.clear();
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: chapters.map((ch) {
              final active = effectiveTopic == ch;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(ch == 'الكل' ? 'كل الفصول (${kBiologyOrigins2027.length})' : ch),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedTopic = ch),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        ...filtered.map((item) {
          final isHidden = _hideBioOrigins && !_revealedBioIds.contains(item.id);
          return InkWell(
            onTap: _hideBioOrigins
                ? () => setState(() {
                      if (_revealedBioIds.contains(item.id)) {
                        _revealedBioIds.remove(item.id);
                      } else {
                        _revealedBioIds.add(item.id);
                      }
                    })
                : null,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.structure,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.8,
                            color: c.text,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.chapter.split(':').first,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: isHidden
                          ? c.muted.withValues(alpha: 0.1)
                          : accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isHidden ? 'اضغط لإظهار المنشأ…' : 'المنشأ: ${item.origin}',
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: isHidden ? FontWeight.w600 : FontWeight.w700,
                        color: isHidden ? c.muted : c.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBiologyLocationFunctionSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF0D9488);
    final chapters = <String>[
      'الكل',
      ...{for (final l in kBiologyLocationFunctions2027) l.chapter},
    ];
    final effectiveTopic =
        chapters.contains(_selectedTopic) ? _selectedTopic : 'الكل';
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = kBiologyLocationFunctions2027.where((item) {
      if (effectiveTopic != 'الكل' && item.chapter != effectiveTopic) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.part.toLowerCase().contains(q) ||
          item.location.toLowerCase().contains(q) ||
          item.function.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _buildBiologySignatureBanner(
          c,
          title: 'بصمة الأحياء — الموقع والوظيفة ✨',
          body: kBiologyLocationFunctionSignature,
          accent: accent,
        ),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث باسم الجزء أو الموقع أو الوظيفة…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: chapters.map((ch) {
              final active = effectiveTopic == ch;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(ch == 'الكل' ? 'كل الفصول (${kBiologyLocationFunctions2027.length})' : ch),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedTopic = ch),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        ...filtered.map((item) {
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.part,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14.2,
                          color: c.text,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        item.chapter.split(':').first,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '📍 الموقع',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.location,
                        style: TextStyle(fontSize: 12.6, height: 1.45, color: c.text),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '⚙️ الوظيفة / الأهمية',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.function,
                        style: TextStyle(fontSize: 12.6, height: 1.45, color: c.text),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBiologyBlanksSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF2563EB);
    final chapters = <String>[
      'الكل',
      ...{for (final b in kBiologyBlanks2027) b.chapter},
    ];
    final effectiveTopic =
        chapters.contains(_selectedTopic) ? _selectedTopic : 'الكل';
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = kBiologyBlanks2027.where((item) {
      if (effectiveTopic != 'الكل' && item.chapter != effectiveTopic) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.template.toLowerCase().contains(q);
    }).toList();

    List<InlineSpan> buildBlankSpans(String tpl, bool hidden) {
      final spans = <InlineSpan>[];
      final reg = RegExp(r'\[([^\]]+)\]');
      int last = 0;
      for (final m in reg.allMatches(tpl)) {
        if (m.start > last) {
          spans.add(TextSpan(text: tpl.substring(last, m.start)));
        }
        final ans = m.group(1)!;
        spans.add(
          TextSpan(
            text: hidden ? ' [ ـــــــــــــ ] ' : ' [$ans] ',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: hidden ? c.muted : accent,
              backgroundColor: hidden
                  ? c.muted.withValues(alpha: 0.14)
                  : accent.withValues(alpha: 0.12),
            ),
          ),
        );
        last = m.end;
      }
      if (last < tpl.length) {
        spans.add(TextSpan(text: tpl.substring(last)));
      }
      return spans;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _buildBiologySignatureBanner(
          c,
          title: 'بصمة الأحياء — الفراغات الوزارية ✨',
          body: kBiologyBlanksSignature,
          accent: accent,
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'ابحث في الفراغات…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilterChip(
              selected: _hideBioBlanks,
              label: Text(_hideBioBlanks ? 'إظهار الأجوبة' : 'اختبر نفسك'),
              avatar: Icon(
                _hideBioBlanks ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                size: 17,
                color: _hideBioBlanks ? Colors.white : accent,
              ),
              selectedColor: accent,
              labelStyle: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: _hideBioBlanks ? Colors.white : accent,
              ),
              onSelected: (v) {
                setState(() {
                  _hideBioBlanks = v;
                  _revealedBioIds.clear();
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: chapters.map((ch) {
              final active = effectiveTopic == ch;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(ch == 'الكل' ? 'كل الفصول (${kBiologyBlanks2027.length})' : ch),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedTopic = ch),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        ...filtered.map((item) {
          final isHidden = _hideBioBlanks && !_revealedBioIds.contains(item.id);
          return InkWell(
            onTap: _hideBioBlanks
                ? () => setState(() {
                      if (_revealedBioIds.contains(item.id)) {
                        _revealedBioIds.remove(item.id);
                      } else {
                        _revealedBioIds.add(item.id);
                      }
                    })
                : null,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${item.number}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 13.2,
                          height: 1.6,
                          color: c.text,
                          fontFamily: 'Cairo',
                        ),
                        children: buildBlankSpans(item.template, isHidden),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBiologyGeneticsSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF7C3AED);
    final topics = <String>[
      'الكل',
      ...{for (final g in kBiologyGenetics2027) g.topic},
    ];
    final effectiveTopic =
        topics.contains(_selectedTopic) ? _selectedTopic : 'الكل';
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = kBiologyGenetics2027.where((item) {
      if (effectiveTopic != 'الكل' && item.topic != effectiveTopic) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.question.toLowerCase().contains(q) ||
          item.year.toLowerCase().contains(q) ||
          item.deduction.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _buildBiologySignatureBanner(
          c,
          title: 'بصمة الوراثة الذهبية ✨',
          body: kBiologyGeneticsSignature,
          accent: accent,
        ),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث بسنة الوزاري أو نص المسألة…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: topics.map((tp) {
              final active = effectiveTopic == tp;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(tp == 'الكل' ? 'كل المواضيع (${kBiologyGenetics2027.length})' : tp),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedTopic = tp),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        ...filtered.map((item) {
          final isOpen = _expandedGeneticsIds.contains(item.id);
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isOpen ? accent.withValues(alpha: 0.45) : c.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() {
                    if (isOpen) {
                      _expandedGeneticsIds.remove(item.id);
                    } else {
                      _expandedGeneticsIds.add(item.id);
                    }
                  }),
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.year,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item.topic,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: c.muted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              isOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                              color: c.muted,
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(
                          item.question,
                          style: TextStyle(
                            fontSize: 13.4,
                            fontWeight: FontWeight.w800,
                            height: 1.5,
                            color: c.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isOpen)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 0, 13, 13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 14),
                        Text(
                          '🔤 الرموز الوراثية:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.symbols,
                          style: TextStyle(fontSize: 12.5, height: 1.45, color: c.text),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '💡 الاستنتاج الوراثي:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF0284C7),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.deduction,
                          style: TextStyle(fontSize: 12.5, height: 1.45, color: c.text),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '🧬 التضريب الوراثي:',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.cross,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.55,
                                  fontWeight: FontWeight.w600,
                                  color: c.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7).withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            '✨ بصمة المسألة: ${item.signatureTip}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        }),
      ],
    );
  }

}

class _GridTileCard extends StatelessWidget {
  const _GridTileCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.colors,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final AppThemeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.border),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: accent, size: 24),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteCard extends StatefulWidget {
  const _NoteCard({
    required this.note,
    required this.colors,
    required this.accent,
    required this.tone,
    required this.mastered,
    required this.onToggleMastered,
  });

  final SubjectNoteItem note;
  final AppThemeColors colors;
  final Color accent;
  final TagTone tone;
  final bool mastered;
  final VoidCallback onToggleMastered;

  @override
  State<_NoteCard> createState() => _NoteCardState();
}

class _NoteCardState extends State<_NoteCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final note = widget.note;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: widget.mastered ? c.okBg.withValues(alpha: 0.35) : c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: widget.mastered ? c.ok.withValues(alpha: 0.5) : c.border,
          width: widget.mastered ? 1.5 : 1.0,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() => _expanded = !_expanded),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  StatusTag(note.category, tone: widget.tone),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      note.topic,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c.muted,
                      ),
                    ),
                  ),
                  if (widget.mastered)
                    Icon(Icons.check_circle_rounded, size: 18, color: c.ok),
                  const SizedBox(width: 4),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: c.muted,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                note.title,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 14.5,
                  color: c.text,
                ),
              ),
              if (!_expanded)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'اضغط لقراءة الشرح…',
                    style: TextStyle(fontSize: 11.5, color: c.primary),
                  ),
                ),
              AnimatedCrossFade(
                duration: const Duration(milliseconds: 220),
                crossFadeState: _expanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                firstChild: const SizedBox.shrink(),
                secondChild: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.border),
                      ),
                      child: SelectableText(
                        note.content,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.65,
                          color: c.text,
                        ),
                      ),
                    ),
                    if (note.example.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: widget.accent.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: widget.accent.withValues(alpha: 0.25)),
                        ),
                        child: Text(
                          note.example,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: widget.onToggleMastered,
                            icon: Icon(
                              widget.mastered
                                  ? Icons.check_circle_rounded
                                  : Icons.check_circle_outline_rounded,
                              size: 18,
                              color: widget.mastered ? c.ok : c.primary,
                            ),
                            label: Text(
                              widget.mastered ? 'تمت المراجعة ✓' : 'فهمتها ✓',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: widget.mastered ? c.ok : c.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'نسخ',
                          icon: Icon(Icons.copy_rounded,
                              size: 19, color: c.muted),
                          onPressed: () {
                            final text = '${note.title}\n${note.content}'
                                '${note.example.isNotEmpty ? '\n${note.example}' : ''}';
                            Clipboard.setData(ClipboardData(text: text));
                            showAppToast(context, 'تم النسخ ✓');
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MindMapPill extends StatelessWidget {
  const _MindMapPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _MindMapBranch extends StatelessWidget {
  const _MindMapBranch({
    required this.colors,
    required this.accent,
    required this.icon,
    required this.title,
    required this.body,
    this.isLast = false,
  });

  final AppThemeColors colors;
  final Color accent;
  final IconData icon;
  final String title;
  final String body;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.surface,
                      width: 2,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: colors.border,
                    ),
                  ),
              ],
            ),
          ),
          Container(
            width: 10,
            height: 2,
            margin: const EdgeInsets.only(top: 15),
            color: accent.withValues(alpha: 0.55),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 15, color: accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (body.trim().isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.55,
                        color: colors.text,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

}
