import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart' show Printing;

import '../../core/utils/app_log.dart';
import 'paper_plan.dart';
import 'practice_paper.dart';

class PaperPreview extends StatefulWidget {
  const PaperPreview({super.key, required this.create});
  final PaperDocument Function() create;
  @override
  State<PaperPreview> createState() => _PaperPreviewState();
}

class _PaperPreviewState extends State<PaperPreview> {
  late PaperDocument _document = widget.create();
  final _zoom = TransformationController();
  bool _answers = false;
  bool _busy = false;
  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _document.toPdf();
      if (!mounted) return;
      final screen = MediaQuery.sizeOf(context);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'imtihanati-${_document.subject}.pdf',
        bounds: Rect.fromLTWH(screen.width / 2, screen.height - 85, 1, 1),
      );
    } catch (e, st) {
      AppLog.error('paper.export', e, st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ الورقة، أعد المحاولة.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleZoom(double width) {
    if (_zoom.value.getMaxScaleOnAxis() > 1.01) {
      _zoom.value = Matrix4.identity();
    } else {
      final factor = (900 / width).clamp(1.6, 3.5);
      _zoom.value = Matrix4.identity()
        ..translateByDouble(-width * (factor - 1), 0, 0, 1)
        ..scaleByDouble(factor, factor, 1, 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final doc = _document;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            doc.subject,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
          ),
          leading: IconButton(
            tooltip: 'تعديل الإعدادات',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(
              Icons.arrow_forward_rounded,
              textDirection: TextDirection.ltr,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'نموذج آخر',
              onPressed: _busy
                  ? null
                  : () {
                      _zoom.value = Matrix4.identity();
                      setState(() {
                        _document = widget.create();
                        _answers = false;
                      });
                    },
              icon: const Icon(Icons.shuffle_rounded),
            ),
            if (!_answers)
              IconButton(
                tooltip: 'تكبير أو تصغير',
                onPressed: () => _toggleZoom(
                  math.min(820, MediaQuery.sizeOf(context).width - 24),
                ),
                icon: const Icon(Icons.zoom_in_rounded),
              ),
            const SizedBox(width: 6),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 5, 16, 13),
                child: Row(
                  children: [
                    Icon(
                      _answers
                          ? Icons.fact_check_outlined
                          : Icons.description_outlined,
                      size: 19,
                      color: c.primary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _answers
                            ? 'الإجابات النموذجية'
                            : '${doc.sections.length} أسئلة  •  ${doc.total} درجة  •  ${doc.time}',
                        style: TextStyle(
                          fontSize: 13,
                          color: c.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _answers
                    ? _Answers(doc)
                    : LayoutBuilder(
                        builder: (context, box) {
                          final width = math.min(820.0, box.maxWidth - 24);
                          return Align(
                            alignment: Alignment.topCenter,
                            child: SizedBox(
                              width: width,
                              child: InteractiveViewer(
                                key: ObjectKey(doc),
                                transformationController: _zoom,
                                constrained: false,
                                minScale: 1,
                                maxScale: 5,
                                alignment: Alignment.topLeft,
                                child: GestureDetector(
                                  onDoubleTap: () => _toggleZoom(width),
                                  child: SizedBox(
                                    width: width,
                                    child: PracticePaper.preview(doc),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () {
                                _zoom.value = Matrix4.identity();
                                setState(() => _answers = !_answers);
                              },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: Text(
                          _answers
                              ? 'العودة إلى الأسئلة'
                              : 'عرض الإجابات النموذجية',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _export,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                        ),
                        icon: _busy
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.file_download_outlined,
                                size: 19,
                              ),
                        label: const Text(
                          'ورقة PDF',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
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

class _Answers extends StatelessWidget {
  const _Answers(this.document);
  final PaperDocument document;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ListView.builder(
      key: ObjectKey(document),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      itemCount: document.sections.length,
      itemBuilder: (_, i) {
        final section = document.sections[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'السؤال ${i + 1}    •    ${document.marks} درجة',
                  style: TextStyle(
                    color: c.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                for (final part in section) ...[
                  const Divider(height: 24, thickness: .5),
                  Row(
                    children: [
                      Text(
                        'الفرع ${part.letter}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${part.points} درجة',
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  for (final (k, q) in part.prompts.indexed) ...[
                    const SizedBox(height: 10),
                    Text(
                      '${part.prompts.length > 1 ? '${k + 1}) ' : ''}${scientificText(q.printedPrompt)}',
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        fontFamilyFallback: const ['PaperSymbols'],
                        height: 1.7,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      q.needsEducationalReview
                          ? 'الإجابة قيد المراجعة التربوية'
                          : scientificText(q.answer),
                      textDirection: RegExp('[ء-ي]').hasMatch(q.answer)
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: c.onSurface,
                        fontFamilyFallback: const ['PaperSymbols'],
                        height: 1.8,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    if (q.year.isNotEmpty)
                      Text(
                        '${q.year}  ${q.round}',
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
