import 'package:material_ui/material_ui.dart';
import '../../../core/constants/app_constants.dart';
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
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final filter = query.trim().toLowerCase();
        bool matches(ChatRoom room) =>
            filter.isEmpty ||
            room.name.toLowerCase().contains(filter) ||
            (room.kind == 'd' &&
                room.id.substring(2).toLowerCase().contains(filter));
        final general =
            rooms.where((r) => r.kind != 'd' && matches(r)).toList();
        final dms = rooms.where((r) => r.kind == 'd' && matches(r)).toList()
          ..sort((a, b) {
            final ua = chatProvider.unreadOfRoom(a.id) > 0;
            final ub = chatProvider.unreadOfRoom(b.id) > 0;
            if (ua != ub) return ua ? -1 : 1;
            return 0;
          });

        Widget roomTile(ChatRoom room) {
          final unread =
              room.kind == 'd' ? chatProvider.unreadOfRoom(room.id) : 0;
          final avatar = room.id == 'news'
              ? '📢'
              : (room.kind == 'd'
                  ? (room.name.trim().isNotEmpty
                      ? room.name.trim().characters.first
                      : '•')
                  : '👥');
          return ListTile(
            selected: room.id == selectedRoomId,
            leading: CircleAvatar(child: Text(avatar)),
            title:
                Text(room.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (unread > 0)
                  StatusTag(chatProvider.unreadBadgeText(unread),
                      tone: TagTone.red),
                if (room.id == selectedRoomId)
                  const Padding(
                    padding: EdgeInsetsDirectional.only(start: 6),
                    child: Icon(Icons.check),
                  ),
              ],
            ),
            onTap: () {
              Navigator.pop(ctx);
              onSelected(room);
            },
          );
        }

        return Directionality(
          textDirection: TextDirection.rtl,
          child: DraggableScrollableSheet(
            initialChildSize: 0.78,
            maxChildSize: 0.94,
            minChildSize: 0.4,
            expand: false,
            builder: (_, scrollController) => Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  const Text('اختر المحادثة',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: const InputDecoration(
                        hintText: '🔍 ابحث عن محادثة أو طالب'),
                    onChanged: (value) => setState(() => query = value),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      children: [
                        if (general.isNotEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Text('المحادثات',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                          ...general.map(roomTile),
                        ],
                        if (dms.isNotEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Text('💬 مراسلة الطلاب',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                          ...dms.take(200).map(roomTile),
                        ],
                      ],
                    ),
                  ),
                ],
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
  required VoidCallback onHistory,
  required Future<void> Function() onDelete,
}) async {
  await showModalBottomSheet(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: AppConstants.reactionEmojis.entries.map((entry) {
                final selected = message.myRx == entry.key;
                return InkWell(
                  onTap: () async {
                    Navigator.pop(ctx);
                    await onReact(selected ? '' : entry.key);
                  },
                  child: CircleAvatar(
                    radius: 22,
                    backgroundColor: selected
                        ? Theme.of(context).colorScheme.primaryContainer
                        : null,
                    child:
                        Text(entry.value, style: const TextStyle(fontSize: 22)),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            if (message.text.isNotEmpty)
              ListTile(
                  leading: const Icon(Icons.copy),
                  title: const Text('نسخ النص'),
                  onTap: () {
                    Navigator.pop(ctx);
                    onCopy();
                  }),
            if (isMine && canWrite)
              ListTile(
                  leading: const Icon(Icons.edit),
                  title: const Text('تعديل'),
                  onTap: () {
                    Navigator.pop(ctx);
                    onEdit();
                  }),
            if (message.ed != null)
              ListTile(
                  leading: const Icon(Icons.history),
                  title: const Text('سجل التعديلات'),
                  onTap: () {
                    Navigator.pop(ctx);
                    onHistory();
                  }),
            if (canDelete)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('حذف الرسالة',
                    style: TextStyle(color: Colors.red)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await onDelete();
                },
              ),
          ],
        ),
      ),
    ),
  );
}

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
          const Text('🕘 سجل التعديلات',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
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
                child: const Text(AppStrings.cancel)),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(AppStrings.delete)),
          ],
        ),
      ) ??
      false;
}
