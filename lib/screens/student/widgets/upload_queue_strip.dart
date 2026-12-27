import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../providers/upload_queue_provider.dart';

/// معاينة الصور المرفوعة مع حالة كل صورة وزر إعادة المحاولة
class UploadQueueStrip extends StatelessWidget {
  final List<UploadQueueItem> items;
  final void Function(String key) onRetry;
  const UploadQueueStrip(
      {super.key, required this.items, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items.map((q) {
        final stLabel = switch (q.status) {
          UploadStatus.wait => 'بالانتظار',
          UploadStatus.uploading => 'جارٍ الرفع…',
          UploadStatus.ok => '✓ تم',
          UploadStatus.error => 'فشل',
        };
        final stCol = q.status == UploadStatus.ok
            ? c.ok
            : (q.status == UploadStatus.error ? c.no : c.muted);
        return SizedBox(
          width: 84,
          child: Column(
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
                        child:
                            Image.memory(q.compressedBytes!, fit: BoxFit.cover),
                      )
                    : const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
              ),
              const SizedBox(height: 3),
              Text(stLabel, style: TextStyle(fontSize: 11, color: stCol)),
              if (q.status == UploadStatus.error) ...[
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
