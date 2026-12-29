import 'package:material_ui/material_ui.dart';

import '../../../models/chat_model.dart';

final _marks = RegExp(r'[\u064B-\u065F\u0670\u0640]');
final _alef = RegExp('[أإآٱ]');
String chatSearchKey(String input) => input
    .trim()
    .toLowerCase()
    .replaceAll(_marks, '')
    .replaceAll(_alef, 'ا')
    .replaceAll('ى', 'ي');

String displayRoomName(String name) =>
    name.replaceFirst(RegExp(r'^(📢|💬|👥)\s*'), '');

IconData roomIcon(String room) {
  if (room == 'news') return Icons.campaign_outlined;
  if (room == 'staff') return Icons.groups_outlined;
  if (room.startsWith('g_')) return Icons.school_outlined;
  return Icons.forum_outlined;
}

class ChatQuote extends StatelessWidget {
  const ChatQuote({
    super.key,
    required this.original,
    this.insideMine = false,
    this.onDismiss,
  });
  final ChatMessage? original;
  final bool insideMine;
  final VoidCallback? onDismiss;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    final accent = insideMine
        ? theme.onPrimary
        : Color.lerp(theme.primary, theme.onSurface, .29)!;
    final message = original;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 8, 6),
      decoration: BoxDecoration(
        color: insideMine
            ? (theme.onPrimary.computeLuminance() > .5
                      ? Colors.black
                      : Colors.white)
                  .withValues(alpha: .13)
            : theme.primary.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.reply_rounded, color: accent, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message != null)
                  Text(
                    message.senderName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: accent,
                      fontSize: 12,
                    ),
                  ),
                Text(
                  message == null
                      ? 'الرسالة الأصلية غير متاحة'
                      : message.text.isEmpty
                      ? 'صورة'
                      : message.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: insideMine ? theme.onPrimary : theme.onSurface,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              tooltip: 'إلغاء الرد',
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
        ],
      ),
    );
  }
}
