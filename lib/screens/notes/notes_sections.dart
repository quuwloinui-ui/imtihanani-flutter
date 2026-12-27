part of 'subject_notes_screen.dart';

extension _NotesSections on _SubjectNotesScreenState {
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
        : _SubjectNotesScreenState._sectionSpecs
            .firstWhere(
              (s) => s.category == category,
              orElse: () => _SubjectNotesScreenState._sectionSpecs.first,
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
                _refresh(() {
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
          onChanged: (_) => _refresh(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في $sectionTitle…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      _refresh(() {});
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
                    onSelected: (_) => _refresh(() => _selectedTopic = topic),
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
                        ? (_SubjectNotesScreenState._sectionSpecs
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
                _refresh(() {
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
}
