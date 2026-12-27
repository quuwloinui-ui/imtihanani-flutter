import 'package:material_ui/material_ui.dart';

import '../../../models/chat_model.dart';
import 'chat_colors.dart';
import 'chat_widgets.dart';

class ChatBody extends StatelessWidget {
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

  const ChatBody({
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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ChatRoomHeader(
          roomName: roomName,
          unreadCount: unreadCount,
          colors: colors,
          onTap: onRoomTap,
        ),
        if (canClear)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextButton(
                onPressed: onClear,
                child: Text('🗑 حذف المحادثة',
                    style: TextStyle(color: colors.error)),
              ),
            ),
          ),
        Expanded(
          child: messages.isEmpty
              ? Center(
                  child: Text(isNews ? 'لا توجد تبليغات' : 'ابدأ المحادثة',
                      style: TextStyle(color: colors.muted)),
                )
              : ChatMessagesList(
                  scrollController: scrollController,
                  messages: messages,
                  roomId: roomId,
                  userCode: userCode,
                  userRole: userRole,
                  isNews: isNews,
                  colors: colors,
                  onMessageTap: onMessageTap,
                  onDeleteNews: onDeleteNews,
                  onOpenImage: onOpenImage,
                ),
        ),
        ChatComposer(
          controller: inputController,
          isNews: isNews,
          editing: editing,
          writable: writable,
          color: colors.muted,
          onSend: onSend,
          onSendImage: onSendImage,
          onCancelEdit: onCancelEdit,
        ),
      ],
    );
  }
}
