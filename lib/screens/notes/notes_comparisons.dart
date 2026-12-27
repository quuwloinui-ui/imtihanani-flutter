part of 'subject_notes_screen.dart';

extension _NotesComparisons on _SubjectNotesScreenState {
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
          boxShadow: c.shadows,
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
                      horizontal: 10,
                      vertical: 5,
                    ),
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
                      horizontal: 8,
                      vertical: 3,
                    ),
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
                  _refresh(() {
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
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color:
                              _masteredTitles.contains(
                                '${rows[i].subject}|${rows[i].id}',
                              )
                              ? c.ok.withValues(alpha: 0.18)
                              : accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color:
                                _masteredTitles.contains(
                                  '${rows[i].subject}|${rows[i].id}',
                                )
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
                            horizontal: 8,
                            vertical: 4,
                          ),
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
    const accent = Color(0xFF8B5CF6);
    final availableTopics = <String>[
      'الكل',
      ...{
        for (final t in _SubjectNotesScreenState._allBiologyComparisons)
          t.topic,
      },
    ];
    final effectiveTopic = availableTopics.contains(_selectedTopic)
        ? _selectedTopic
        : 'الكل';

    final items = _SubjectNotesScreenState._allBiologyComparisons.where((t) {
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
                child: const Icon(
                  Icons.compare_arrows_rounded,
                  color: accent,
                  size: 24,
                ),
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
                      '${_SubjectNotesScreenState._allBiologyComparisons.length} جدول مقارنة لكافة الفصول',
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
            hintText: 'ابحث باسم المقارنة…',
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
              _refresh(() {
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
                          style: TextStyle(fontSize: 11.2, color: c.muted),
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
                                          horizontal: 10,
                                          vertical: 10,
                                        ),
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
                                            horizontal: 10,
                                            vertical: 9,
                                          ),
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
                              horizontal: 10,
                              vertical: 8,
                            ),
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
                                  _refresh(() {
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
                              icon: Icon(
                                Icons.copy_rounded,
                                size: 18,
                                color: c.muted,
                              ),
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
}
