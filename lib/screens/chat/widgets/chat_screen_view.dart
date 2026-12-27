import 'package:material_ui/material_ui.dart';

import '../../../models/chat_model.dart';
import 'chat_body.dart';
import 'chat_colors.dart';

class ChatScreenView extends StatelessWidget {
  const ChatScreenView({
    super.key,
    required this.roomName,
    required this.roomId,
    required this.unreadCount,
    required this.canClear,
    required this.isNews,
    required this.writable,
    required this.userCode,
    required this.userRole,
    required this.messages,
    required this.colors,
    required this.inputController,
    required this.scrollController,
    required this.editing,
    required this.onRoomTap,
    required this.onClear,
    required this.onMessageTap,
    required this.onDeleteNews,
    required this.onOpenImage,
    required this.onSend,
    required this.onSendImage,
    required this.onCancelEdit,
  });

  final String roomName;
  final String roomId;
  final int unreadCount;
  final bool canClear;
  final bool isNews;
  final bool writable;
  final String userCode;
  final String userRole;
  final List<ChatMessage> messages;
  final AppThemeColorsAdapter colors;
  final TextEditingController inputController;
  final ScrollController scrollController;
  final bool editing;
  final VoidCallback onRoomTap;
  final VoidCallback onClear;
  final ValueChanged<ChatMessage> onMessageTap;
  final ValueChanged<ChatMessage> onDeleteNews;
  final ValueChanged<String> onOpenImage;
  final VoidCallback onSend;
  final VoidCallback onSendImage;
  final VoidCallback onCancelEdit;

  @override
  Widget build(BuildContext context) => ChatBody(
        roomName: roomName,
        roomId: roomId,
        unreadCount: unreadCount,
        canClear: canClear,
        isNews: isNews,
        writable: writable,
        userCode: userCode,
        userRole: userRole,
        messages: messages,
        colors: colors,
        inputController: inputController,
        scrollController: scrollController,
        editing: editing,
        onRoomTap: onRoomTap,
        onClear: onClear,
        onMessageTap: onMessageTap,
        onDeleteNews: onDeleteNews,
        onOpenImage: onOpenImage,
        onSend: onSend,
        onSendImage: onSendImage,
        onCancelEdit: onCancelEdit,
      );
}
