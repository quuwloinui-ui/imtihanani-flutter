import 'package:material_ui/material_ui.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/chat_model.dart';
import '../../../widgets/status_tag.dart';
import 'chat_colors.dart';

class ChatRoomHeader extends StatelessWidget {
  final String roomName;
  final int unreadCount;
  final AppThemeColorsAdapter colors;
  final VoidCallback onTap;

  const ChatRoomHeader({
    super.key,
    required this.roomName,
    required this.unreadCount,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  roomName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (unreadCount > 0) ...[
                StatusTag(unreadCount >= 3 ? '+3' : unreadCount.toString(),
                    tone: TagTone.red),
                const SizedBox(width: 6),
              ],
              Icon(Icons.keyboard_arrow_down_rounded, color: colors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatMessagesList extends StatelessWidget {
  final ScrollController scrollController;
  final List<ChatMessage> messages;
  final String roomId;
  final String userCode;
  final String userRole;
  final bool isNews;
  final AppThemeColorsAdapter colors;
  final ValueChanged<ChatMessage> onMessageTap;
  final ValueChanged<ChatMessage> onDeleteNews;
  final void Function(String imageId) onOpenImage;

  const ChatMessagesList({
    super.key,
    required this.scrollController,
    required this.messages,
    required this.roomId,
    required this.userCode,
    required this.userRole,
    required this.isNews,
    required this.colors,
    required this.onMessageTap,
    required this.onDeleteNews,
    required this.onOpenImage,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      itemCount: messages.length,
      itemBuilder: (context, i) {
        final message = messages[i];
        final mine = !isNews && message.senderCode == userCode;
        return Align(
          alignment: mine
              ? AlignmentDirectional.centerStart
              : AlignmentDirectional.centerEnd,
          child: GestureDetector(
            onTap: () => onMessageTap(message),
            child: Container(
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.8),
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: mine ? colors.primary : colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: mine ? null : Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${message.senderName}${message.senderRole != "student" && !isNews ? " · ${AppConstants.roleLabel(message.senderRole)}" : ""}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: mine ? colors.onPrimary : colors.primary,
                    ),
                  ),
                  if (message.img.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: () => onOpenImage(message.img),
                      child: AuthImage(
                        apiPath: 'cpic?id=${Uri.encodeComponent(message.img)}',
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ],
                  if (message.text.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(message.text,
                        style: TextStyle(
                            color: mine ? colors.onPrimary : colors.text)),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        Formatters.formatDateTime(message.at),
                        style: TextStyle(
                            fontSize: 10.5,
                            color: (mine ? colors.onPrimary : colors.muted)
                                .withValues(alpha: 0.75)),
                      ),
                      if (message.ed != null)
                        Text(
                          ' · معدّلة',
                          style: TextStyle(
                            fontSize: 10.5,
                            decoration: TextDecoration.underline,
                            color: mine ? colors.onPrimary : colors.primary,
                          ),
                        ),
                      if (isNews && AppConstants.isFullAdmin(userRole))
                        InkWell(
                          onTap: () => onDeleteNews(message),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(start: 8),
                            child: Text(AppStrings.delete,
                                style: TextStyle(
                                    fontSize: 11, color: colors.error)),
                          ),
                        ),
                    ],
                  ),
                  if (message.rx.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      children: message.rx.entries.map((entry) {
                        final emoji =
                            AppConstants.reactionEmojis[entry.key] ?? '';
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: colors.background,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                                color: message.myRx == entry.key
                                    ? colors.warning
                                    : colors.border),
                          ),
                          child: Text('$emoji ${entry.value}',
                              style: TextStyle(
                                  fontSize: 11.5, color: colors.text)),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ChatComposer extends StatelessWidget {
  final TextEditingController controller;
  final bool isNews;
  final bool editing;
  final bool writable;
  final Color color;
  final VoidCallback onSend;
  final VoidCallback onSendImage;
  final VoidCallback onCancelEdit;

  const ChatComposer({
    super.key,
    required this.controller,
    required this.isNews,
    required this.editing,
    required this.writable,
    required this.color,
    required this.onSend,
    required this.onSendImage,
    required this.onCancelEdit,
  });

  @override
  Widget build(BuildContext context) {
    if (!writable) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          isNews
              ? 'التبليغات من الإدارة للقراءة فقط'
              : 'هذه المجموعة للقراءة فقط — الكتابة للمصحح والمساعد والمدير. يمكنك التفاعل مع الرسائل.',
          style: TextStyle(color: color, fontSize: 12.5),
          textAlign: TextAlign.center,
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (editing)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('✏️ تعديل الرسالة',
                      style: TextStyle(fontSize: 13)),
                  TextButton(
                      onPressed: onCancelEdit,
                      child: const Text(AppStrings.cancel)),
                ],
              ),
            ),
          Row(
            children: [
              if (!isNews && !editing)
                IconButton(
                    onPressed: onSendImage,
                    icon: const Icon(Icons.photo_camera_outlined),
                    tooltip: 'إرسال صورة'),
              Expanded(
                child: TextField(
                  controller: controller,
                  maxLength: 1000,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText:
                        isNews ? 'اكتب تبليغاً يصل للجميع…' : 'اكتب رسالة…',
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                  ),
                  onSubmitted: (_) => onSend(),
                ),
              ),
              const SizedBox(width: 6),
              ElevatedButton(
                  onPressed: onSend,
                  child: Text(editing
                      ? AppStrings.save
                      : (isNews ? 'نشر' : AppStrings.send))),
            ],
          ),
        ],
      ),
    );
  }
}
