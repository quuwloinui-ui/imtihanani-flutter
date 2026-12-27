part of 'subject_notes_screen.dart';

extension _NotesBiology on _SubjectNotesScreenState {
  Widget _buildBiologySignatureBanner(
    AppThemeColors c, {
    required String title,
    required String body,
    required Color accent,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFFEF3C7).withValues(alpha: 0.72),
            accent.withValues(alpha: 0.08),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFFD97706),
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: Color(0xFFB45309),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 12.2,
                    height: 1.5,
                    color: c.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBiologyOriginSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF10B981);
    final chapters = <String>[
      'الكل',
      ...{for (final o in kBiologyOrigins2027) o.chapter},
    ];
    final effectiveTopic =
        chapters.contains(_selectedTopic) ? _selectedTopic : 'الكل';
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = kBiologyOrigins2027.where((item) {
      if (effectiveTopic != 'الكل' && item.chapter != effectiveTopic) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.structure.toLowerCase().contains(q) ||
          item.origin.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _buildBiologySignatureBanner(
          c,
          title: 'بصمة الأحياء — ما منشأ ✨',
          body: kBiologyOriginSignature,
          accent: accent,
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => _refresh(() {}),
                decoration: InputDecoration(
                  hintText: 'ابحث باسم التركيب أو المنشأ…',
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
            ),
            const SizedBox(width: 8),
            FilterChip(
              selected: _hideBioOrigins,
              label: Text(_hideBioOrigins ? 'إظهار المنشأ' : 'وضع الاختبار'),
              avatar: Icon(
                _hideBioOrigins ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                size: 17,
                color: _hideBioOrigins ? Colors.white : accent,
              ),
              selectedColor: accent,
              labelStyle: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: _hideBioOrigins ? Colors.white : accent,
              ),
              onSelected: (v) {
                _refresh(() {
                  _hideBioOrigins = v;
                  _revealedBioIds.clear();
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: chapters.map((ch) {
              final active = effectiveTopic == ch;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(ch == 'الكل' ? 'كل الفصول (${kBiologyOrigins2027.length})' : ch),
                  selected: active,
                  onSelected: (_) => _refresh(() => _selectedTopic = ch),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        ...filtered.map((item) {
          final isHidden = _hideBioOrigins && !_revealedBioIds.contains(item.id);
          return InkWell(
            onTap: _hideBioOrigins
                ? () => _refresh(() {
                      if (_revealedBioIds.contains(item.id)) {
                        _revealedBioIds.remove(item.id);
                      } else {
                        _revealedBioIds.add(item.id);
                      }
                    })
                : null,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.structure,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.8,
                            color: c.text,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.chapter.split(':').first,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: isHidden
                          ? c.muted.withValues(alpha: 0.1)
                          : accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isHidden ? 'اضغط لإظهار المنشأ…' : 'المنشأ: ${item.origin}',
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: isHidden ? FontWeight.w600 : FontWeight.w700,
                        color: isHidden ? c.muted : c.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBiologyLocationFunctionSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF0D9488);
    final chapters = <String>[
      'الكل',
      ...{for (final l in kBiologyLocationFunctions2027) l.chapter},
    ];
    final effectiveTopic =
        chapters.contains(_selectedTopic) ? _selectedTopic : 'الكل';
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = kBiologyLocationFunctions2027.where((item) {
      if (effectiveTopic != 'الكل' && item.chapter != effectiveTopic) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.part.toLowerCase().contains(q) ||
          item.location.toLowerCase().contains(q) ||
          item.function.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _buildBiologySignatureBanner(
          c,
          title: 'بصمة الأحياء — الموقع والوظيفة ✨',
          body: kBiologyLocationFunctionSignature,
          accent: accent,
        ),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => _refresh(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث باسم الجزء أو الموقع أو الوظيفة…',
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
            children: chapters.map((ch) {
              final active = effectiveTopic == ch;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(ch == 'الكل' ? 'كل الفصول (${kBiologyLocationFunctions2027.length})' : ch),
                  selected: active,
                  onSelected: (_) => _refresh(() => _selectedTopic = ch),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        ...filtered.map((item) {
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.part,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14.2,
                          color: c.text,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        item.chapter.split(':').first,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '📍 الموقع',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.location,
                        style: TextStyle(fontSize: 12.6, height: 1.45, color: c.text),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '⚙️ الوظيفة / الأهمية',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.function,
                        style: TextStyle(fontSize: 12.6, height: 1.45, color: c.text),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBiologyBlanksSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF2563EB);
    final chapters = <String>[
      'الكل',
      ...{for (final b in kBiologyBlanks2027) b.chapter},
    ];
    final effectiveTopic =
        chapters.contains(_selectedTopic) ? _selectedTopic : 'الكل';
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = kBiologyBlanks2027.where((item) {
      if (effectiveTopic != 'الكل' && item.chapter != effectiveTopic) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.template.toLowerCase().contains(q);
    }).toList();

    List<InlineSpan> buildBlankSpans(String tpl, bool hidden) {
      final spans = <InlineSpan>[];
      final reg = RegExp(r'\[([^\]]+)\]');
      int last = 0;
      for (final m in reg.allMatches(tpl)) {
        if (m.start > last) {
          spans.add(TextSpan(text: tpl.substring(last, m.start)));
        }
        final ans = m.group(1)!;
        spans.add(
          TextSpan(
            text: hidden ? ' [ ـــــــــــــ ] ' : ' [$ans] ',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: hidden ? c.muted : accent,
              backgroundColor: hidden
                  ? c.muted.withValues(alpha: 0.14)
                  : accent.withValues(alpha: 0.12),
            ),
          ),
        );
        last = m.end;
      }
      if (last < tpl.length) {
        spans.add(TextSpan(text: tpl.substring(last)));
      }
      return spans;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _buildBiologySignatureBanner(
          c,
          title: 'بصمة الأحياء — الفراغات الوزارية ✨',
          body: kBiologyBlanksSignature,
          accent: accent,
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => _refresh(() {}),
                decoration: InputDecoration(
                  hintText: 'ابحث في الفراغات…',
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
            ),
            const SizedBox(width: 8),
            FilterChip(
              selected: _hideBioBlanks,
              label: Text(_hideBioBlanks ? 'إظهار الأجوبة' : 'اختبر نفسك'),
              avatar: Icon(
                _hideBioBlanks ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                size: 17,
                color: _hideBioBlanks ? Colors.white : accent,
              ),
              selectedColor: accent,
              labelStyle: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: _hideBioBlanks ? Colors.white : accent,
              ),
              onSelected: (v) {
                _refresh(() {
                  _hideBioBlanks = v;
                  _revealedBioIds.clear();
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: chapters.map((ch) {
              final active = effectiveTopic == ch;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(ch == 'الكل' ? 'كل الفصول (${kBiologyBlanks2027.length})' : ch),
                  selected: active,
                  onSelected: (_) => _refresh(() => _selectedTopic = ch),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        ...filtered.map((item) {
          final isHidden = _hideBioBlanks && !_revealedBioIds.contains(item.id);
          return InkWell(
            onTap: _hideBioBlanks
                ? () => _refresh(() {
                      if (_revealedBioIds.contains(item.id)) {
                        _revealedBioIds.remove(item.id);
                      } else {
                        _revealedBioIds.add(item.id);
                      }
                    })
                : null,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${item.number}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 13.2,
                          height: 1.6,
                          color: c.text,
                          fontFamily: 'Cairo',
                        ),
                        children: buildBlankSpans(item.template, isHidden),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBiologyGeneticsSection(AppThemeColors c, String subject) {
    const accent = Color(0xFF7C3AED);
    final topics = <String>[
      'الكل',
      ...{for (final g in kBiologyGenetics2027) g.topic},
    ];
    final effectiveTopic =
        topics.contains(_selectedTopic) ? _selectedTopic : 'الكل';
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = kBiologyGenetics2027.where((item) {
      if (effectiveTopic != 'الكل' && item.topic != effectiveTopic) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.question.toLowerCase().contains(q) ||
          item.year.toLowerCase().contains(q) ||
          item.deduction.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _buildBiologySignatureBanner(
          c,
          title: 'بصمة الوراثة الذهبية ✨',
          body: kBiologyGeneticsSignature,
          accent: accent,
        ),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => _refresh(() {}),
          decoration: InputDecoration(
            hintText: 'ابحث بسنة الوزاري أو نص المسألة…',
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
            children: topics.map((tp) {
              final active = effectiveTopic == tp;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(tp == 'الكل' ? 'كل المواضيع (${kBiologyGenetics2027.length})' : tp),
                  selected: active,
                  onSelected: (_) => _refresh(() => _selectedTopic = tp),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        ...filtered.map((item) {
          final isOpen = _expandedGeneticsIds.contains(item.id);
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isOpen ? accent.withValues(alpha: 0.45) : c.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _refresh(() {
                    if (isOpen) {
                      _expandedGeneticsIds.remove(item.id);
                    } else {
                      _expandedGeneticsIds.add(item.id);
                    }
                  }),
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.year,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item.topic,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: c.muted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              isOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                              color: c.muted,
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(
                          item.question,
                          style: TextStyle(
                            fontSize: 13.4,
                            fontWeight: FontWeight.w800,
                            height: 1.5,
                            color: c.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isOpen)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 0, 13, 13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 14),
                        const Text(
                          '🔤 الرموز الوراثية:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.symbols,
                          style: TextStyle(fontSize: 12.5, height: 1.45, color: c.text),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '💡 الاستنتاج الوراثي:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF0284C7),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.deduction,
                          style: TextStyle(fontSize: 12.5, height: 1.45, color: c.text),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '🧬 التضريب الوراثي:',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.cross,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.55,
                                  fontWeight: FontWeight.w600,
                                  color: c.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7).withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            '✨ بصمة المسألة: ${item.signatureTip}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
