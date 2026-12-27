part of 'subject_notes_screen.dart';

extension _NotesPoems on _SubjectNotesScreenState {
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
                _refresh(() {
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
                _refresh(() {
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
          onChanged: (_) => _refresh(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث بعنوان القصيدة، الشاعر، أو بيت شعري...',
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
                  onSelected: (_) => _refresh(() => _selectedTopic = style),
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
                      _refresh(() {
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
                                        return const Padding(
                                          padding: EdgeInsets.symmetric(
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
                                          _refresh(() {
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
}
