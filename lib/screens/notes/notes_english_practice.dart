part of 'subject_notes_screen.dart';

extension _NotesEnglishPractice on _SubjectNotesScreenState {
  Widget _buildEnglishSpellingSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF10B981);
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
                _refresh(() {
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
              style: const TextStyle(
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
          onChanged: (_) => _refresh(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في الإملاءات والبادئات والمرادفات...',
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
                        style: const TextStyle(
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
                          const Text(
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
                                style: const TextStyle(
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
                        const Text(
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
    const accent = Color(0xFFF59E0B);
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
                _refresh(() {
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
              style: const TextStyle(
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
                  onSelected: (_) => _refresh(() => _selectedMatchingUnit = u),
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
          onChanged: (_) => _refresh(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في التوصيلات...',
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
                        style: const TextStyle(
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
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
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
    const accent = Color(0xFFEC4899);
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
                _refresh(() {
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
              style: const TextStyle(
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
          onChanged: (_) => _refresh(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث بالفعل أو المعنى العربي...',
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
                        style: const TextStyle(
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
}
