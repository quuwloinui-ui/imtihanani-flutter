import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/theme_provider.dart';
import '../../../providers/upload_queue_provider.dart';

/// معاينة الصور المرفوعة مع حالة كل صورة وزر إعادة المحاولة
class UploadQueueStrip extends StatelessWidget {
  final List<UploadQueueItem> items;
  final void Function(String key) onRetry;
  const UploadQueueStrip({
    super.key,
    required this.items,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final online = context.select<UploadQueueProvider, bool>((p) => p.online);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items.map((q) {
        final stLabel = switch (q.status) {
          UploadStatus.wait => online ? 'بالانتظار' : 'بانتظار الإنترنت',
          UploadStatus.uploading => 'جارٍ الرفع…',
          UploadStatus.ok => 'حُفظت على الخادم',
          UploadStatus.error =>
            q.retryOnReconnect && !online ? 'بانتظار الإنترنت' : 'تعذّر الرفع',
        };
        final stCol = q.status == UploadStatus.ok
            ? c.ok
            : (q.status == UploadStatus.error ? c.no : c.muted);
        return SizedBox(
          width: 84,
          child: Column(
            children: [
              Stack(
                children: [
                  Container(
                    width: 84,
                    height: 112,
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: c.border),
                    ),
                    child: q.compressedBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              q.compressedBytes!,
                              fit: BoxFit.cover,
                            ),
                          )
                        : q.status != UploadStatus.uploading
                        ? Center(
                            child: Icon(
                              q.status == UploadStatus.ok
                                  ? Icons.check_circle_rounded
                                  : q.status == UploadStatus.error
                                  ? Icons.error_outline
                                  : Icons.schedule,
                              color: stCol,
                            ),
                          )
                        : const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                  ),
                  if (q.status == UploadStatus.wait ||
                      q.status == UploadStatus.error)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: IconButton.filled(
                        tooltip: 'إلغاء رفع الصورة',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => context
                            .read<UploadQueueProvider>()
                            .cancelPending(q.key),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(stLabel, style: TextStyle(fontSize: 11, color: stCol)),
              if (q.status == UploadStatus.error) ...[
                if (q.errorMsg.isNotEmpty)
                  Text(
                    q.errorMsg,
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
                TextButton(
                  onPressed: () => onRetry(q.key),
                  child: const Text('إعادة', style: TextStyle(fontSize: 11)),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }
}
