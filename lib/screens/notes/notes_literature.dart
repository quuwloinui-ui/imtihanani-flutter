part of 'subject_notes_screen.dart';

extension _NotesLiterature on _SubjectNotesScreenState {
  Widget _buildArabicAdabGrid(AppThemeColors c, String subject) {
    final accent = _subjectAccent(subject);
    final poets = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'صيغ الشعراء')
        .toList();
    final meanings = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'معاني الأدب')
        .toList();
    final dates = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'ولادة ووفاة الشعراء')
        .toList();
    final defs = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'تعاريف')
        .toList();
    final defsTopics = {for (final d in defs) d.topic}.length;
    final sims = kSubjectNotes2027
        .where((n) => n.subject == subject && n.category == 'كيف تقرأ متشابهات الأدب')
        .toList();
    final poemsCount = {for (final m in meanings) m.topic}.length;

    return ListView(
      key: const ValueKey('notes_arabic_adab_grid'),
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
                child: Icon(Icons.auto_stories_rounded, color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الأدب — $subject',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'اختر القسم الذي تريد مراجعته في الأدب.',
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
              title: 'صيغ الشعراء',
              subtitle: '${poets.length} شاعر · دلائل الصيغ الوزارية',
              icon: Icons.person_search_rounded,
              accent: const Color(0xFF2563EB),
              colors: c,
              onTap: () {
                _refresh(() {
                  _selectedCategory = 'صيغ الشعراء';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'معاني الأدب',
              subtitle: '${meanings.length} معنى · $poemsCount قصائد',
              icon: Icons.menu_book_rounded,
              accent: const Color(0xFFE11D48),
              colors: c,
              onTap: () {
                _refresh(() {
                  _selectedCategory = 'معاني الأدب';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'ولادة ووفاة الشعراء',
              subtitle: '${dates.length} شاعر وأديب',
              icon: Icons.cake_rounded,
              accent: const Color(0xFFF59E0B),
              colors: c,
              onTap: () {
                _refresh(() {
                  _selectedCategory = 'ولادة ووفاة الشعراء';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'ملخص الشعراء',
              subtitle: '${kArabicPoetsSummary2027.length} شاعر · مخطط ذهني',
              icon: Icons.hub_rounded,
              accent: const Color(0xFF7C3AED),
              colors: c,
              onTap: () {
                _refresh(() {
                  _selectedCategory = 'ملخص الشعراء';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'قصائد الأدب',
              subtitle: '${kArabicPoems2027.length} قصائد · وزن وقافية',
              icon: Icons.format_quote_rounded,
              accent: const Color(0xFF0F766E),
              colors: c,
              onTap: () {
                _refresh(() {
                  _selectedCategory = 'قصائد الأدب';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'تعاريف الأدب',
              subtitle: '${defs.length} تعريف · $defsTopics محاور',
              icon: Icons.menu_book_rounded,
              accent: const Color(0xFF2563EB),
              colors: c,
              onTap: () {
                _refresh(() {
                  _selectedCategory = 'تعاريف';
                  _selectedTopic = 'الكل';
                  _searchCtrl.clear();
                });
              },
            ),
            _GridTileCard(
              title: 'كيف تقرأ متشابهات الأدب',
              subtitle: '${sims.length} مجموعة متشابهات',
              icon: Icons.compare_rounded,
              accent: const Color(0xFF9333EA),
              colors: c,
              onTap: () {
                _refresh(() {
                  _selectedCategory = 'كيف تقرأ متشابهات الأدب';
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

  Widget _buildPoetsMindMapSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF7C3AED);
    final q = _searchCtrl.text.trim().toLowerCase();

    final countries = <String>[
      'الكل',
      ...{for (final p in kArabicPoetsSummary2027) p.country},
    ];
    final effectiveCountry =
        countries.contains(_selectedTopic) ? _selectedTopic : 'الكل';

    final items = kArabicPoetsSummary2027
        .where((p) => effectiveCountry == 'الكل' || p.country == effectiveCountry)
        .where((p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.country.toLowerCase().contains(q) ||
          (p.school?.toLowerCase().contains(q) ?? false) ||
          (p.poetTrait?.toLowerCase().contains(q) ?? false) ||
          (p.workTitle?.toLowerCase().contains(q) ?? false) ||
          (p.workTrait?.toLowerCase().contains(q) ?? false) ||
          p.works.any((w) => w.toLowerCase().contains(q));
    }).toList();

    final done = items
        .where((p) => _masteredTitles.contains('اللغة العربية|${p.id}'))
        .length;
    final ratio = items.isEmpty ? 0.0 : done / items.length;

    return ListView(
      key: const ValueKey('notes_arabic_poets_mindmap'),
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
                  if (_expandedMindMapIds.length >= items.length) {
                    _expandedMindMapIds.clear();
                  } else {
                    _expandedMindMapIds.addAll(items.map((e) => e.id));
                  }
                });
              },
              icon: Icon(
                _expandedMindMapIds.length >= items.length
                    ? Icons.unfold_less_rounded
                    : Icons.unfold_more_rounded,
                size: 18,
                color: accent,
              ),
              label: Text(
                _expandedMindMapIds.length >= items.length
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
                child: const Icon(Icons.hub_rounded, color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ملخص الشعراء — مخطط ذهني',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${items.length} شاعر وأديب مرتبون كمخططات ذهنية تفاعلية.',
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
            hintText: 'ابحث باسم الشاعر، المدرسة، القصيدة، أو المؤلفات...',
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
            children: countries.map((country) {
              final active = effectiveCountry == country;
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text(
                    country == 'الكل' ? 'كل البلدان' : country,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  selected: active,
                  onSelected: (_) => _refresh(() => _selectedTopic = country),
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
                'لا توجد نتائج مطابقة للبحث في ملخص الشعراء.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 13),
              ),
            ),
          )
        else
          ...items.map((poet) {
            final expanded = _expandedMindMapIds.contains(poet.id);
            final key = 'اللغة العربية|${poet.id}';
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
                          _expandedMindMapIds.remove(poet.id);
                        } else {
                          _expandedMindMapIds.add(poet.id);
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
                              gradient: LinearGradient(
                                colors: [
                                  accent,
                                  accent.withValues(alpha: 0.72),
                                ],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.hub_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  poet.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15.5,
                                    color: c.text,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    _MindMapPill(
                                      label: poet.lifespan,
                                      color: accent,
                                    ),
                                    _MindMapPill(
                                      label: poet.country,
                                      color: const Color(0xFF059669),
                                    ),
                                    _MindMapPill(
                                      label: poet.bookRef,
                                      color: const Color(0xFF0284C7),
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
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Divider(color: c.border, height: 12),
                                const SizedBox(height: 4),
                                _MindMapBranch(
                                  colors: c,
                                  accent: const Color(0xFFF59E0B),
                                  icon: Icons.event_note_rounded,
                                  title: 'الولادة والوفاة',
                                  body: poet.death == null
                                      ? poet.birth
                                      : '${poet.birth}\n${poet.death}',
                                ),
                                if (poet.school != null)
                                  _MindMapBranch(
                                    colors: c,
                                    accent: const Color(0xFF8B5CF6),
                                    icon: Icons.account_balance_rounded,
                                    title: 'المدرسة التي ينتمي إليها',
                                    body: poet.school!,
                                  ),
                                if (poet.poetTrait != null)
                                  _MindMapBranch(
                                    colors: c,
                                    accent: const Color(0xFF2563EB),
                                    icon: Icons.auto_awesome_rounded,
                                    title: poet.poetTraitLabel ?? 'ميزة الشاعر',
                                    body: poet.poetTrait!,
                                  ),
                                if (poet.workTitle != null ||
                                    poet.workTrait != null)
                                  _MindMapBranch(
                                    colors: c,
                                    accent: const Color(0xFF10B981),
                                    icon: Icons.edit_note_rounded,
                                    title: poet.workTitle != null
                                        ? '${poet.workTitleLabel ?? 'العمل الأدبي'}: ${poet.workTitle}'
                                        : (poet.workTraitLabel ?? 'العمل الأدبي'),
                                    body: [
                                      if (poet.genre != null) poet.genre!,
                                      if (poet.workTrait != null)
                                        '${poet.workTraitLabel ?? 'الميزة'}: ${poet.workTrait!}',
                                    ].join('\n'),
                                  ),
                                if (poet.works.isNotEmpty)
                                  _MindMapBranch(
                                    colors: c,
                                    accent: const Color(0xFFE11D48),
                                    icon: Icons.library_books_rounded,
                                    title: 'مؤلفاته',
                                    body: poet.works
                                        .map((w) => '• $w')
                                        .join('\n'),
                                    isLast: true,
                                  ),
                                const SizedBox(height: 6),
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
                                      tooltip: 'نسخ المخطط الذهني',
                                      onPressed: () {
                                        final buf = StringBuffer()
                                          ..writeln('${poet.name} (${poet.lifespan}) - ${poet.country} [${poet.bookRef}]')
                                          ..writeln('• الولادة: ${poet.birth}');
                                        if (poet.death != null) {
                                          buf.writeln('• الوفاة: ${poet.death}');
                                        }
                                        if (poet.school != null) {
                                          buf.writeln('• المدرسة: ${poet.school}');
                                        }
                                        if (poet.poetTrait != null) {
                                          buf.writeln('• ${poet.poetTraitLabel ?? 'ميزة الشاعر'}: ${poet.poetTrait}');
                                        }
                                        if (poet.workTitle != null) {
                                          buf.writeln('• ${poet.workTitleLabel ?? 'العمل'}: ${poet.workTitle}');
                                        }
                                        if (poet.genre != null) {
                                          buf.writeln('• ${poet.genre}');
                                        }
                                        if (poet.workTrait != null) {
                                          buf.writeln('• ${poet.workTraitLabel ?? 'ميزة العمل'}: ${poet.workTrait}');
                                        }
                                        if (poet.works.isNotEmpty) {
                                          buf.writeln('• مؤلفاته: ${poet.works.join(' | ')}');
                                        }
                                        Clipboard.setData(
                                          ClipboardData(text: buf.toString()),
                                        );
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('تم نسخ المخطط الذهني للشاعر'),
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
}
