import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/chat_model.dart';
import '../../../providers/chat_provider.dart';
import '../../../widgets/status_tag.dart';
import 'chat_sheets.dart';

Future<void> openChatRoomPicker({
  required BuildContext context,
  required List<ChatRoom> rooms,
  required String selectedRoomId,
  required ChatProvider chatProvider,
  required ValueChanged<ChatRoom> onSelected,
}) => showChatRoomPicker(
  context: context,
  rooms: rooms,
  selectedRoomId: selectedRoomId,
  chatProvider: chatProvider,
  onSelected: onSelected,
);

Future<void> showChatHistory({
  required BuildContext context,
  required List<Map<String, dynamic>> history,
}) => showChatEditHistory(context: context, history: history);

Future<void> clearChatRoom({
  required BuildContext context,
  required String roomId,
  required Future<bool> Function() clearOperation,
  required VoidCallback onCleared,
}) async {
  if (!await confirmClearChat(context)) return;
  final cleared = await clearOperation();
  if (!context.mounted || !cleared) return;
  showAppToast(context, 'تم حذف المحادثة');
  onCleared();
}

Future<void> openChatMessageActions({
  required BuildContext context,
  required ChatMessage message,
  required String roomId,
  required String userCode,
  required String userRole,
  required bool canWrite,
  required Future<void> Function(String reaction) onReact,
  required VoidCallback onEdit,
  required VoidCallback onReply,
  required VoidCallback onHistory,
  required Future<void> Function() onDelete,
}) async {
  final mine = message.senderCode.toLowerCase() == userCode.toLowerCase();
  final canDelete = roomId == 'news'
      ? AppConstants.isFullAdmin(userRole)
      : AppConstants.isManager(userRole) &&
            (roomId != 'staff' || AppConstants.isAdmin(userRole) || mine);
  await showChatMessageActions(
    context: context,
    message: message,
    roomId: roomId,
    userRole: userRole,
    isMine: mine,
    canWrite: canWrite,
    canDelete: canDelete,
    onReact: onReact,
    onReply: onReply,
    onCopy: () async {
      try {
        await Clipboard.setData(ClipboardData(text: message.text));
        if (context.mounted) showAppToast(context, 'تم النسخ');
      } catch (_) {
        if (context.mounted) {
          showAppToast(context, 'تعذّر النسخ', isError: true);
        }
      }
    },
    onEdit: onEdit,
    onHistory: onHistory,
    onDelete: onDelete,
  );
}
