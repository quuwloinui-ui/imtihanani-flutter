import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../widgets/app_header.dart';
import '../../../widgets/drawing_canvas.dart';
import '../../../widgets/status_tag.dart';
import 'grading_paper_sections.dart';
import 'grading_paper_view_data.dart';
import 'grading_toolbar.dart';
import '../grading_paper_controller.dart';

class GradingPaperView extends StatelessWidget {
  const GradingPaperView({
    super.key,
    required this.controller,
    required this.data,
    required this.callbacks,
  });

  final GradingPaperController controller;
  final GradingPaperViewData data;
  final GradingPaperViewCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final colors = data.colors;
    final canEdit = data.role == 'grader';
    final canReplyObjection = canEdit || AppConstants.isManager(data.role);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: SubPageHeader(
          title: '${canEdit ? "تصحيح: " : "ورقة: "}${data.name}',
        ),
        body: data.loading
            ? const Center(child: CircularProgressIndicator())
            : controller.loadError
            ? Center(
                child: FilledButton.icon(
                  onPressed: controller.loadPaper,
                  icon: const Icon(Icons.refresh),
                  label: const Text('إعادة تحميل الورقة'),
                ),
              )
            : ListView(
                key: ValueKey(data.code),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                children: [
                  if (data.submission.n > 0)
                    GradingToolbar(
                      canEdit: canEdit,
                      tool: data.tool,
                      inkColor: data.inkColor,
                      inkHex: data.themeProvider.inkHex,
                      colors: colors,
                      strokeWidth: data.strokeWidth,
                      zoom: data.zoom,
                      hasUndo: data.undoStack.isNotEmpty,
                      onToolChanged: callbacks.onToolChanged,
                      onColorChanged: callbacks.onColorChanged,
                      onStrokeWidthChanged: callbacks.onStrokeWidthChanged,
                      onZoomChanged: callbacks.onZoomChanged,
                      onUndo: callbacks.onUndo,
                    ),
                  if (canEdit && controller.redoStack.isNotEmpty)
                    TextButton.icon(
                      onPressed: controller.redo,
                      icon: const Icon(Icons.redo),
                      label: const Text('إعادة التأشير'),
                    ),
                  if (controller.draftStatus.isNotEmpty)
                    Text(controller.draftStatus, textAlign: TextAlign.center),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primarySoft,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                data.code.toUpperCase(),
                                style: TextStyle(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              data.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${data.submission.n} صفحة',
                            style: TextStyle(color: colors.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (data.exam.aimgs.isNotEmpty)
                    Card(
                      child: ExpansionTile(
                        title: const Text(
                          AppStrings.modelAnswer,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          12,
                          0,
                          12,
                          12,
                        ),
                        children: [
                          for (final image in data.exam.aimgs)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: AuthImage(
                                apiPath: 'pic?id=$image',
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (data.submission.n == 0)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Text(
                            'لم يسلّم الطالب أي صفحة',
                            style: TextStyle(color: colors.muted),
                          ),
                        ),
                      ),
                    )
                  else
                    for (
                      var index = 0;
                      index < data.submission.pages.length;
                      index++
                    )
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.bg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: colors.border),
                                    ),
                                    child: Text(
                                      'صفحة ${index + 1}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (data.submission.graded)
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        end: 6,
                                      ),
                                      child: StatusTag(
                                        'الدرجة ${Formatters.formatNum(data.submission.total)}',
                                        tone: TagTone.green,
                                      ),
                                    ),
                                  ElevatedButton(
                                    onPressed: () => callbacks.onOpenFullscreen(
                                      index,
                                      canEdit,
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(0, 34),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                    ),
                                    child: Text(
                                      canEdit ? '🔍 تكبير وتصحيح' : '🔍 تكبير',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: data.tool == DrawTool.hand
                                    ? const BouncingScrollPhysics()
                                    : const NeverScrollableScrollPhysics(),
                                child: SizedBox(
                                  width:
                                      (MediaQuery.of(context).size.width - 56) *
                                      data.zoom,
                                  child: AnnotatedPageWidget(
                                    apiPath:
                                        'img?e=${data.exam.id}&c=${data.code}&i=${data.submission.pages[index].i}',
                                    strokes: data.strokesPerPage[index],
                                    editable: canEdit,
                                    tool: data.tool,
                                    inkColor: data.inkColor,
                                    strokeWidth: data.strokeWidth,
                                    onPushUndo: callbacks.onPushUndo,
                                    onStrokesChanged:
                                        controller.notifyViewChanged,
                                    initialBytes: index == 0
                                        ? controller.firstPage
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  if (data.objection != null)
                    _ObjectionCard(
                      data: data,
                      canReply: canReplyObjection,
                      onReply: callbacks.onReply,
                    ),
                  GradingScoringCard(
                    exam: data.exam,
                    colors: colors,
                    themeProvider: data.themeProvider,
                    canEdit: canEdit,
                    saving: data.saving,
                    speechAvailable: data.speechAvailable,
                    listening: data.listening,
                    scoreControllers: data.scoreControllers,
                    commentController: data.commentController,
                    newPhraseController: data.newPhraseController,
                    onAppendComment: callbacks.onAppendComment,
                    onToggleDictation: callbacks.onToggleDictation,
                    onAddPhrase: callbacks.onAddPhrase,
                    onSave: callbacks.onSave,
                  ),
                ],
              ),
      ),
    );
  }
}

class _ObjectionCard extends StatelessWidget {
  const _ObjectionCard({
    required this.data,
    required this.canReply,
    required this.onReply,
  });

  final GradingPaperViewData data;
  final bool canReply;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final objection = data.objection!;
    final colors = data.colors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '📩 طلب مراجعة من الطالب',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                StatusTag(
                  objection.status == 'open' ? 'مفتوح' : 'تم الرد',
                  tone: objection.status == 'open'
                      ? TagTone.red
                      : TagTone.green,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              objection.q >= 0 && objection.q < data.exam.qs.length
                  ? data.exam.qs[objection.q].n
                  : AppStrings.overallGrade,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(objection.text),
            const SizedBox(height: 10),
            if (objection.status == 'open')
              if (canReply) ...[
                TextField(
                  controller: data.objectionReplyController,
                  maxLines: 3,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    hintText:
                        'اشرح قرارك، وإن عدّلت الدرجة فاحفظها أولاً من الأسفل',
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: onReply,
                  child: const Text('إرسال الرد وإغلاق الطلب'),
                ),
              ] else
                Text(
                  'بانتظار رد المصحح.',
                  style: TextStyle(color: colors.muted),
                )
            else
              Text(
                'الرد: ${objection.reply}',
                style: TextStyle(color: colors.muted),
              ),
          ],
        ),
      ),
    );
  }
}
