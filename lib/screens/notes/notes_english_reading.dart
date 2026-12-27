part of 'subject_notes_screen.dart';

extension _NotesEnglishReading on _SubjectNotesScreenState {
  Widget _buildEnglishPassagesSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF0EA5E9);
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
                  _refresh(() {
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
                colors: [accent.withValues(alpha: 0.16), c.surface],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: accent.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.article_rounded, color: accent, size: 24),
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
                      _refresh(() {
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
            onChanged: (_) => _refresh(() {}),
            decoration: InputDecoration(
              hintText: 'ابحث داخل ${activeSection?.name ?? "القطعة"}...',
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
                            style: const TextStyle(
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
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.45,
                                    color: Color(0xFF059669),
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
              '${filteredPassages.length} قطعة',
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
            hintText: 'ابحث عن قطعة استيعابية...',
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
                child: const Icon(Icons.article_rounded, color: accent),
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
              trailing: const Icon(Icons.chevron_right_rounded, color: accent),
              onTap: () {
                _refresh(() {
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
    const accent = Color(0xFF8B5CF6);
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
              '${items.length} أقسام',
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
            hintText: 'ابحث في القطعة الخارجية...',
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
                      child: const Icon(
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
                          const Text(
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
                                    style: const TextStyle(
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
}
