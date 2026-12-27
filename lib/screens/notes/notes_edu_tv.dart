part of 'subject_notes_screen.dart';

extension _NotesEduTv on _SubjectNotesScreenState {
  Widget _buildEduTvSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF06B6D4);
    final q = _searchCtrl.text.trim().toLowerCase();

    final availableChapters = <String>[
      'الكل',
      ...{for (final e in kBiologyEduTv2027) e.chapter},
    ];
    final effectiveChapter = availableChapters.contains(_selectedTopic)
        ? _selectedTopic
        : 'الكل';

    final availableTypes = <String>[
      'الكل',
      ...{for (final e in kBiologyEduTv2027) e.type},
    ];
    final effectiveType = availableTypes.contains(_selectedEduTvType)
        ? _selectedEduTvType
        : 'الكل';

    final items = kBiologyEduTv2027
        .where(
          (e) => effectiveChapter == 'الكل' || e.chapter == effectiveChapter,
        )
        .where((e) => effectiveType == 'الكل' || e.type == effectiveType)
        .where((e) {
          if (q.isEmpty) return true;
          return e.question.toLowerCase().contains(q) ||
              e.answer.toLowerCase().contains(q) ||
              e.week.toLowerCase().contains(q) ||
              e.chapter.toLowerCase().contains(q) ||
              e.type.toLowerCase().contains(q) ||
              e.tableRows.any(
                (r) => r.any((cell) => cell.toLowerCase().contains(q)),
              );
        })
        .toList();

    final done = items
        .where((e) => _masteredTitles.contains('edutv|${e.id}'))
        .length;
    final ratio = items.isEmpty ? 0.0 : done / items.length;

    return ListView(
      key: const ValueKey('notes_content_biology_edutv'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                _refresh(() {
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
                child: const Icon(
                  Icons.live_tv_rounded,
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
          onChanged: (_) => _refresh(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث في أسئلة وحلول التلفزيون التربوي...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: q.isNotEmpty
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
                  onSelected: (_) => _refresh(() => _selectedTopic = chapter),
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
                  onSelected: (_) => _refresh(() => _selectedEduTvType = type),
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
        boxShadow: c.shadows,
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
                      horizontal: 9,
                      vertical: 4,
                    ),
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
                      horizontal: 8,
                      vertical: 4,
                    ),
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
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.table_chart_rounded,
                            size: 12,
                            color: Color(0xFF8B5CF6),
                          ),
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
                      _refresh(() {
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
                      horizontal: 10,
                      vertical: 5,
                    ),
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
                        Icon(
                          Icons.open_in_new_rounded,
                          size: 13,
                          color: Color(0xFF06B6D4),
                        ),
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
                      top: Radius.circular(28),
                    ),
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
                              color: accent.withValues(alpha: 0.22),
                            ),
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
                                  child: Icon(
                                    Icons.live_tv_rounded,
                                    size: 20,
                                    color: accent,
                                  ),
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
                                          fontSize: 11.5,
                                          color: c.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => Navigator.of(sheetCtx).pop(),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: c.muted,
                                  ),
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
                                  color: accent.withValues(alpha: 0.28),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.help_outline_rounded,
                                        size: 16,
                                        color: accent,
                                      ),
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
                                  color: c.ok.withValues(alpha: 0.28),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.verified_rounded,
                                        size: 16,
                                        color: c.ok,
                                      ),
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
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: accent.withValues(
                                              alpha: 0.3,
                                            ),
                                          ),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: Table(
                                          defaultColumnWidth:
                                              const IntrinsicColumnWidth(),
                                          border: TableBorder.symmetric(
                                            inside: BorderSide(
                                              color: c.border.withValues(
                                                alpha: 0.7,
                                              ),
                                            ),
                                          ),
                                          children: [
                                            TableRow(
                                              decoration: BoxDecoration(
                                                color: accent.withValues(
                                                  alpha: 0.16,
                                                ),
                                              ),
                                              children: item.tableHeaders
                                                  .map(
                                                    (h) => Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                            vertical: 10,
                                                          ),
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
                                            ...item.tableRows.asMap().entries.map((
                                              rowEntry,
                                            ) {
                                              final isEven =
                                                  rowEntry.key.isEven;
                                              return TableRow(
                                                decoration: BoxDecoration(
                                                  color: isEven
                                                      ? c.surface
                                                      : accent.withValues(
                                                          alpha: 0.04,
                                                        ),
                                                ),
                                                children: rowEntry.value
                                                    .map(
                                                      (cell) => ConstrainedBox(
                                                        constraints:
                                                            const BoxConstraints(
                                                              maxWidth: 220,
                                                            ),
                                                        child: Padding(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 12,
                                                                vertical: 9,
                                                              ),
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
                                            }),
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
                          border: Border(top: BorderSide(color: c.border)),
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
                                        ? '\n\n${item.tableHeaders.join(' | ')}\n${item.tableRows.map((r) => r.join(' | ')).join('\n')}'
                                        : '';
                                    Clipboard.setData(
                                      ClipboardData(
                                        text:
                                            '${item.question}\n\n${item.answer}$tableTxt',
                                      ),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('تم نسخ السؤال والجواب'),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.copy_rounded,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'نسخ',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: mastered ? c.ok : accent,
                                  ),
                                  onPressed: () {
                                    _refresh(() {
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
}
