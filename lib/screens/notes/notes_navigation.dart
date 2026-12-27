part of 'subject_notes_screen.dart';

extension _NotesNavigation on _SubjectNotesScreenState {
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
                _refresh(() {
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
                _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
                  _refresh(() {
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
            final specs = _SubjectNotesScreenState._sectionSpecs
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
                ? _SubjectNotesScreenState._allBiologyComparisons.length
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
                ? {for (final t in _SubjectNotesScreenState._allBiologyComparisons) t.topic}.length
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
                    _refresh(() {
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
}
