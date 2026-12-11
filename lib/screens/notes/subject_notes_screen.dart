import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/data/subject_notes_2027.dart';
import '../../services/study_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../widgets/status_tag.dart';

class SubjectNotesScreen extends StatefulWidget {
  const SubjectNotesScreen({super.key, this.initialSubject});

  final String? initialSubject;

  @override
  State<SubjectNotesScreen> createState() => _SubjectNotesScreenState();
}

class _SubjectNotesScreenState extends State<SubjectNotesScreen> {
  late String _selectedSubject;
  String _selectedCategory = 'الكل';
  final _searchCtrl = TextEditingController();

  static const _categories = [
    'الكل',
    'قانون مهم',
    'قاعدة ذهبية',
    'تنبيه وزاري',
    'خلاصة',
    'ملاحظة',
  ];

  @override
  void initState() {
    super.initState();
    _selectedSubject = (widget.initialSubject != null &&
            kSevenSubjects.contains(widget.initialSubject))
        ? widget.initialSubject!
        : kSevenSubjects.first;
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
      'قانون مهم' => TagTone.primary,
      'قاعدة ذهبية' => TagTone.green,
      'تنبيه وزاري' => TagTone.orange,
      'خلاصة' => TagTone.primary,
      _ => TagTone.neutral,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final q = _searchCtrl.text.trim().toLowerCase();

    final subjectNotes = kSubjectNotes2027
        .where((n) => n.subject == _selectedSubject)
        .where((n) =>
            _selectedCategory == 'الكل' || n.category == _selectedCategory)
        .where((n) {
      if (q.isEmpty) return true;
      return n.title.toLowerCase().contains(q) ||
          n.topic.toLowerCase().contains(q) ||
          n.content.toLowerCase().contains(q) ||
          n.example.toLowerCase().contains(q);
    }).toList();

    final accent = _subjectAccent(_selectedSubject);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        // ─── بطاقة تعريفية لقسم الملاحظات ───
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
                child: Icon(_subjectIcon(_selectedSubject),
                    color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ملاحظات المواد السبعة (حرفياً من الملازم)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'كل القوانين، القواعد الذهبية، والتنبيهات الوزارية مرتّبة حسب المادة.',
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'تصدير PDF للطباعة',
                onPressed: subjectNotes.isEmpty
                    ? null
                    : () => StudyPdfService.printSubjectNotes(
                          _selectedSubject,
                          subjectNotes,
                        ),
                icon: Icon(Icons.picture_as_pdf_rounded, color: accent),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ─── شريط المواد السبعة ───
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kSevenSubjects.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final subj = kSevenSubjects[idx];
              final selected = subj == _selectedSubject;
              final sAccent = _subjectAccent(subj);
              final count =
                  kSubjectNotes2027.where((n) => n.subject == subj).length;
              return InkWell(
                onTap: () => setState(() {
                  _selectedSubject = subj;
                  _selectedCategory = 'الكل';
                }),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? sAccent : c.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected ? sAccent : c.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _subjectIcon(subj),
                        size: 16,
                        color: selected ? Colors.white : sAccent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$subj ($count)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: selected ? Colors.white : c.text,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // ─── بحث وتصفية النوع ───
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في ملاحظات $_selectedSubject…',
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
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _categories.map((cat) {
              final active = _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(cat, style: const TextStyle(fontSize: 12)),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        if (subjectNotes.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(Icons.search_off_rounded, size: 36, color: c.muted),
                  const SizedBox(height: 8),
                  Text(
                    'لا توجد ملاحظات مطابقة للبحث في $_selectedSubject.',
                    style: TextStyle(color: c.muted, fontSize: 13),
                  ),
                ],
              ),
            ),
          )
        else
          ...subjectNotes.map((note) => _NoteCard(
                note: note,
                colors: c,
                accent: accent,
                tone: _categoryTone(note.category),
              )),
      ],
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.colors,
    required this.accent,
    required this.tone,
  });

  final SubjectNoteItem note;
  final AppThemeColors colors;
  final Color accent;
  final TagTone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StatusTag(note.category, tone: tone),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  note.topic,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colors.muted,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'نسخ الملاحظة',
                icon: Icon(Icons.copy_rounded, size: 18, color: colors.muted),
                onPressed: () {
                  final text = '${note.title}\n${note.content}'
                      '${note.example.isNotEmpty ? '\n${note.example}' : ''}';
                  Clipboard.setData(ClipboardData(text: text));
                  showAppToast(context, 'تم نسخ الملاحظة ✓');
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            note.title,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 14.5,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: colors.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border),
            ),
            child: SelectableText(
              note.content,
              style: TextStyle(
                fontSize: 13,
                height: 1.65,
                color: colors.text,
              ),
            ),
          ),
          if (note.example.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.25)),
              ),
              child: Text(
                note.example,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
