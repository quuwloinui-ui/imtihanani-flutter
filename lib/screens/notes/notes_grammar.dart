part of 'subject_notes_screen.dart';

extension _NotesGrammar on _SubjectNotesScreenState {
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
                _refresh(() {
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
                _refresh(() {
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
                _refresh(() {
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
                child: _ChartViewer(chart.assetPath, fullScreen: true),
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
                _refresh(() {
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
                  onSelected: (_) => _refresh(() => _selectedTopic = t),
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
                    child: _ChartViewer(chart.assetPath, fullScreen: false),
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
}
