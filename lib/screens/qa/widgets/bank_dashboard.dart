part of 'booklet_qa_widgets.dart';

class BankInteractiveDashboard extends StatelessWidget {
  const BankInteractiveDashboard({
    super.key,
    required this.colors,
    required this.controller,
    required this.isOwner,
    required this.onAddQuestion,
  });

  final AppThemeColors colors;
  final BookletQaController controller;
  final bool isOwner;
  final VoidCallback onAddQuestion;

  static const List<Color> _calmTints = [
    Color(0xFF2E7D6B), // أخضر هادئ
    Color(0xFF4A6FA5), // أزرق رمادي هادئ
    Color(0xFF6C638E), // لافندر مطفأ
    Color(0xFF8C7A5B), // رملي دافئ
    Color(0xFF4F7978), // تيل هادئ
    Color(0xFF7C6A76), // موف ترابي
    Color(0xFF5D7A58), // زيتوني ناعم
  ];

  static IconData _subjectIcon(String subj) {
    if (subj.contains('إسلامية')) return Icons.mosque_rounded;
    if (subj.contains('عربية')) return Icons.menu_book_rounded;
    if (subj.contains('إنكليزية')) return Icons.translate_rounded;
    if (subj.contains('أحياء')) return Icons.biotech_rounded;
    if (subj.contains('رياضيات')) return Icons.functions_rounded;
    if (subj.contains('فيزياء')) return Icons.bolt_rounded;
    if (subj.contains('كيمياء')) return Icons.science_rounded;
    return Icons.auto_stories_rounded;
  }

  void _openChaptersSheet(BuildContext context, String subj, Color tint) {
    final chapMap = controller.chaptersWithCountsFor(subj);
    final chapEntries = chapMap.entries.toList();
    final totalSubj = controller.countForSubject(subj);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.62,
          minChildSize: 0.4,
          maxChildSize: 0.88,
          expand: false,
          builder: (_, scrollCtrl) {
            return Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: colors.muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: tint.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(_subjectIcon(subj), color: tint, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                subj,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: colors.text,
                                ),
                              ),
                              Text(
                                '$totalSubj سؤال · ${chapEntries.length} فصول ومواضيع',
                                style: TextStyle(fontSize: 12, color: colors.muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: Icon(Icons.close_rounded, color: colors.muted),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: colors.border),
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      children: [
                        // خيار المادة كاملة
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            controller.selectSubjectAndChapter(subj, 'الكل');
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: tint.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: tint.withValues(alpha: 0.4)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.all_inclusive_rounded,
                                    color: tint, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'كل فصول $subj',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: colors.text,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$totalSubj سؤال',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: tint,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(Icons.arrow_back_ios_new_rounded,
                                    size: 14, color: tint),
                              ],
                            ),
                          ),
                        ),
                        ...chapEntries.asMap().entries.map((entry) {
                          final i = entry.key;
                          final ch = entry.value.key;
                          final cnt = entry.value.value;
                          final isSel = controller.selectedSubject == subj &&
                              controller.selectedChapter == ch;
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              controller.selectSubjectAndChapter(subj, ch);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 13),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? tint.withValues(alpha: 0.14)
                                    : colors.bg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSel ? tint : colors.border,
                                  width: isSel ? 1.6 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: tint.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${i + 1}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: tint,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      ch,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: colors.text,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '$cnt سؤال',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.muted,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(Icons.arrow_back_ios_new_rounded,
                                      size: 13, color: colors.muted),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = controller.totalBankCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'اختر المادة والفصل',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: colors.text,
                      ),
                    ),
                    Text(
                      '$total سؤال وزاري جاهز للمذاكرة',
                      style: TextStyle(fontSize: 12, color: colors.muted),
                    ),
                  ],
                ),
              ),
              if (isOwner)
                ElevatedButton.icon(
                  onPressed: controller.mutating ? null : onAddQuestion,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('إضافة', style: TextStyle(fontSize: 12.5)),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 106,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: AppConstants.iraqi6thSubjects.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final subj = AppConstants.iraqi6thSubjects[idx];
              final count = controller.countForSubject(subj);
              final active = controller.selectedSubject == subj;
              final tint = _calmTints[idx % _calmTints.length];
              return GestureDetector(
                onTap: () => _openChaptersSheet(context, subj, tint),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: active ? 152 : 140,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: active
                        ? tint.withValues(alpha: 0.14)
                        : colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: active ? tint : colors.border,
                      width: active ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: tint.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(_subjectIcon(subj),
                                color: tint, size: 18),
                          ),
                          if (active)
                            Icon(Icons.check_circle_rounded,
                                color: tint, size: 18),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subj,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '$count سؤال',
                            style: TextStyle(
                              color: colors.muted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (controller.selectedSubject != 'الكل') ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: colors.primarySoft.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${controller.selectedSubject} · ${controller.selectedChapter}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () => controller.selectSubjectAndChapter('الكل', 'الكل'),
                icon: const Icon(Icons.close_rounded, size: 15),
                label: const Text('عرض الكل', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}
