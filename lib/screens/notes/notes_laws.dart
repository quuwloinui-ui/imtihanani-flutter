part of 'subject_notes_screen.dart';

extension _NotesLaws on _SubjectNotesScreenState {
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
    const accent = Color(0xFF0EA5E9);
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
                _refresh(() {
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
            children: List.generate(kMathLaws2027.length, (i) {
              final ch = kMathLaws2027[i];
              final selected = i == chapIdx;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  selected: selected,
                  onSelected: (_) {
                    _refresh(() {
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
              const Icon(Icons.functions_rounded, color: accent, size: 22),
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
          onChanged: (_) => _refresh(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في قوانين ${activeChap.title}...',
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
                    style: const TextStyle(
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
                            const Text(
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
                          const Text(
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
    const accent = Color(0xFF0EA5E9);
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
                _refresh(() {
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
            children: List.generate(kPhysicsLaws2027.length, (i) {
              final ch = kPhysicsLaws2027[i];
              final selected = i == chapIdx;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  selected: selected,
                  onSelected: (_) {
                    _refresh(() {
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
              const Icon(Icons.bolt_rounded, color: accent, size: 22),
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
          onChanged: (_) => _refresh(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في قوانين ${activeChap.title}...',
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
                    style: const TextStyle(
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
                          const Text(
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
}
