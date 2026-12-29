import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import 'chat_tools.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/chat_model.dart';
import '../../../providers/chat_provider.dart';
import '../../../widgets/status_tag.dart';

Future<void> showChatRoomPicker({
  required BuildContext context,
  required List<ChatRoom> rooms,
  required String selectedRoomId,
  required ChatProvider chatProvider,
  required ValueChanged<ChatRoom> onSelected,
}) async {
  String query = '';
  bool onlyUnread = false;
  final counts = chatProvider.unreadSnapshot();
  final names = {for (final room in rooms) room.id: chatSearchKey(room.name)};
  int unread(ChatRoom room) => counts[room.id] ?? 0;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        final c = Theme.of(ctx).colorScheme;
        final filtered = rooms
            .where(
              (room) =>
                  (!onlyUnread || unread(room) > 0) &&
                  (query.isEmpty ||
                      names[room.id]!.contains(query) ||
                      (room.kind == 'd' &&
                          room.id.toLowerCase().contains(query))),
            )
            .toList();
        final visible = [
          ...filtered.where((r) => unread(r) > 0),
          ...filtered.where((r) => unread(r) == 0),
        ];
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: FractionallySizedBox(
              heightFactor: .87,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'اختر المحادثة',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'إغلاق',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            decoration: const InputDecoration(
                              hintText: 'ابحث بالاسم أو الكود',
                              prefixIcon: Icon(Icons.search_rounded),
                              isDense: true,
                            ),
                            onChanged: (value) =>
                                update(() => query = chatSearchKey(value)),
                          ),
                        ),
                        IconButton(
                          tooltip: 'غير المقروءة فقط',
                          icon: Icon(
                            onlyUnread
                                ? Icons.mark_chat_unread_rounded
                                : Icons.mark_chat_unread_outlined,
                            color: onlyUnread ? c.primary : c.onSurfaceVariant,
                          ),
                          onPressed: () =>
                              update(() => onlyUnread = !onlyUnread),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: visible.isEmpty
                          ? Center(
                              child: Text(
                                onlyUnread
                                    ? 'لا توجد محادثات غير مقروءة'
                                    : 'لا توجد نتائج',
                              ),
                            )
                          : ListView.builder(
                              key: ValueKey((query, onlyUnread)),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              itemCount: visible.length,
                              itemBuilder: (_, i) {
                                final room = visible[i];
                                final selected = room.id == selectedRoomId;
                                final count = unread(room);
                                final name = displayRoomName(room.name);
                                return ListTile(
                                  selected: selected,
                                  selectedTileColor: c.primaryContainer,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor: selected
                                        ? c.surface
                                        : c.primaryContainer,
                                    foregroundColor: c.primary,
                                    child: room.kind == 'd' && name.isNotEmpty
                                        ? Text(name.characters.first)
                                        : Icon(roomIcon(room.id), size: 21),
                                  ),
                                  title: Text.rich(
                                    TextSpan(
                                      text: name,
                                      semanticsLabel: room.name,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  subtitle:
                                      room.kind == 'd' &&
                                          room.id.startsWith('d_')
                                      ? Text(
                                          room.id.substring(2).toUpperCase(),
                                          style: const TextStyle(fontSize: 11),
                                        )
                                      : null,
                                  trailing: count > 0
                                      ? StatusTag(
                                          count > 99 ? '99+' : '$count',
                                          tone: TagTone.red,
                                        )
                                      : selected
                                      ? Icon(
                                          Icons.check_circle_rounded,
                                          color: c.primary,
                                        )
                                      : null,
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    onSelected(room);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showChatMessageActions({
  required BuildContext context,
  required ChatMessage message,
  required String roomId,
  required String userRole,
  required bool isMine,
  required bool canWrite,
  required bool canDelete,
  required Future<void> Function(String reaction) onReact,
  required VoidCallback onCopy,
  required VoidCallback onEdit,
  required VoidCallback onReply,
  required VoidCallback onHistory,
  required Future<void> Function() onDelete,
}) async {
  final news = roomId == 'news';
  await showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) {
      final c = Theme.of(ctx).colorScheme;
      Widget action(
        String label,
        IconData icon,
        VoidCallback run, {
        bool destructive = false,
      }) => ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Icon(icon, color: destructive ? c.error : c.primary, size: 22),
        title: Text(
          label,
          style: TextStyle(
            color: destructive ? c.error : c.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        onTap: () {
          Navigator.pop(ctx);
          run();
        },
      );
      return Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
            children: [
              if (!news) ...[
                Wrap(
                  alignment: WrapAlignment.spaceAround,
                  spacing: 2,
                  runSpacing: 5,
                  children: [
                    for (final entry in AppConstants.reactionEmojis.entries)
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () async {
                          Navigator.pop(ctx);
                          await onReact(
                            message.myRx == entry.key ? '' : entry.key,
                          );
                        },
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: message.myRx == entry.key
                              ? c.primaryContainer
                              : null,
                          child: Text(
                            entry.value,
                            style: const TextStyle(
                              fontSize: 22,
                              fontFamily: 'ChatEmoji',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Divider(color: c.outlineVariant, thickness: .5),
                if (canWrite)
                  action('رد على الرسالة', Icons.reply_rounded, onReply),
              ],
              if (message.text.isNotEmpty)
                action('نسخ النص', Icons.copy_rounded, onCopy),
              if (!news && isMine && canWrite)
                action('تعديل', Icons.edit_outlined, onEdit),
              if (message.wasEdited)
                action('سجل التعديلات', Icons.history_rounded, onHistory),
              if (canDelete)
                action(
                  news ? 'حذف التبليغ' : 'حذف الرسالة',
                  Icons.delete_outline_rounded,
                  onDelete,
                  destructive: true,
                ),
            ],
          ),
        ),
      );
    },
  );
}

Future<bool> confirmMessageRemoval(
  BuildContext context, {
  required bool isNews,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isNews ? 'حذف التبليغ؟' : 'حذف الرسالة؟'),
        content: const Text('سيُحذف المحتوى للجميع ولا يمكن التراجع.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppStrings.delete,
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    ) ??
    false;

Future<void> showChatEditHistory({
  required BuildContext context,
  required List<Map<String, dynamic>> history,
}) async {
  await showModalBottomSheet(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'سجل التعديلات',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < history.length; i++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${i == 0 ? "النص الأصلي" : (i == history.length - 1 ? "النص الحالي" : "نسخة $i")} · ${Formatters.formatDateTime((history[i]['at'] as num?)?.toInt() ?? 0)}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 4),
                    Text((history[i]['t'] ?? '(بدون نص)').toString()),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

Future<bool> confirmClearChat(BuildContext context) async {
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('حذف المحادثة'),
          content: const Text('حذف هذه المحادثة بالكامل؟ لا يمكن التراجع.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AppStrings.cancel),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(AppStrings.delete),
            ),
          ],
        ),
      ) ??
      false;
}
