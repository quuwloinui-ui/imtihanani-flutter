part of 'subject_notes_screen.dart';

class _GridTileCard extends StatelessWidget {
  const _GridTileCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.colors,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final AppThemeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.border, width: .5),
          boxShadow: colors.shadows,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            colors.tileIcon(icon, accent),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteCard extends StatefulWidget {
  const _NoteCard({
    required this.note,
    required this.colors,
    required this.accent,
    required this.tone,
    required this.mastered,
    required this.onToggleMastered,
  });

  final SubjectNoteItem note;
  final AppThemeColors colors;
  final Color accent;
  final TagTone tone;
  final bool mastered;
  final VoidCallback onToggleMastered;

  @override
  State<_NoteCard> createState() => _NoteCardState();
}

class _NoteCardState extends State<_NoteCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final note = widget.note;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: widget.mastered ? c.okBg.withValues(alpha: 0.35) : c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: widget.mastered ? c.ok.withValues(alpha: 0.5) : c.border,
          width: widget.mastered ? 1.5 : 1.0,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() => _expanded = !_expanded),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  StatusTag(note.category, tone: widget.tone),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      note.topic,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c.muted,
                      ),
                    ),
                  ),
                  if (widget.mastered)
                    Icon(Icons.check_circle_rounded, size: 18, color: c.ok),
                  const SizedBox(width: 4),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: c.muted,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                note.title,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 14.5,
                  color: c.text,
                ),
              ),
              if (!_expanded)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'اضغط لقراءة الشرح…',
                    style: TextStyle(fontSize: 11.5, color: c.primary),
                  ),
                ),
              AnimatedCrossFade(
                duration: const Duration(milliseconds: 220),
                crossFadeState: _expanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                firstChild: const SizedBox.shrink(),
                secondChild: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.border),
                      ),
                      child: SelectableText(
                        note.content,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.65,
                          color: c.text,
                        ),
                      ),
                    ),
                    if (note.example.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: widget.accent.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: widget.accent.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Text(
                          note.example,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: widget.onToggleMastered,
                            icon: Icon(
                              widget.mastered
                                  ? Icons.check_circle_rounded
                                  : Icons.check_circle_outline_rounded,
                              size: 18,
                              color: widget.mastered ? c.ok : c.primary,
                            ),
                            label: Text(
                              widget.mastered ? 'تمت المراجعة ✓' : 'فهمتها ✓',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: widget.mastered ? c.ok : c.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'نسخ',
                          icon: Icon(
                            Icons.copy_rounded,
                            size: 19,
                            color: c.muted,
                          ),
                          onPressed: () {
                            final text =
                                '${note.title}\n${note.content}'
                                '${note.example.isNotEmpty ? '\n${note.example}' : ''}';
                            Clipboard.setData(ClipboardData(text: text));
                            showAppToast(context, 'تم النسخ ✓');
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MindMapPill extends StatelessWidget {
  const _MindMapPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _MindMapBranch extends StatelessWidget {
  const _MindMapBranch({
    required this.colors,
    required this.accent,
    required this.icon,
    required this.title,
    required this.body,
    this.isLast = false,
  });

  final AppThemeColors colors;
  final Color accent;
  final IconData icon;
  final String title;
  final String body;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.surface, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 2, color: colors.border)),
              ],
            ),
          ),
          Container(
            width: 10,
            height: 2,
            margin: const EdgeInsets.only(top: 15),
            color: accent.withValues(alpha: 0.55),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 15, color: accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (body.trim().isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.55,
                        color: colors.text,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartViewer extends StatefulWidget {
  const _ChartViewer(this.path, {required this.fullScreen});
  final String path;
  final bool fullScreen;

  @override
  State<_ChartViewer> createState() => _ChartViewerState();
}

class _ChartViewerState extends State<_ChartViewer> {
  final _transform = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_updateLevel);
  }

  void _updateLevel() {
    final scale = _transform.value.getMaxScaleOnAxis();
    final high = scale > (_zoomed ? 1.05 : 1.2);
    if (high != _zoomed) setState(() => _zoomed = high);
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final level = _zoomed ? 'detail' : 'preview';
    final path = widget.path.replaceFirst(
      'grammar_charts/',
      'grammar_charts/$level/',
    );
    return InteractiveViewer(
      transformationController: _transform,
      minScale: widget.fullScreen ? 0.7 : 1.0,
      maxScale: widget.fullScreen ? 6.0 : 4.0,
      child: Center(
        child: Image.asset(path, fit: BoxFit.contain, gaplessPlayback: true),
      ),
    );
  }
}
