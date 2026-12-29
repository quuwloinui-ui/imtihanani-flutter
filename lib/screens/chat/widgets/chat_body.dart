import 'package:material_ui/material_ui.dart';

import '../../../models/chat_model.dart';
import 'chat_colors.dart';
import 'chat_widgets.dart';

class ChatBody extends StatelessWidget {
  const ChatBody({
    super.key,
    required this.messages,
    required this.originals,
    required this.userCode,
    required this.userRole,
    required this.roomId,
    required this.isNews,
    required this.colors,
    required this.filtered,
    required this.loading,
    required this.failed,
    required this.writable,
    required this.scrollController,
    this.keyFor,
    required this.onMessageTap,
    this.onReply,
    required this.onOpenImage,
  });
  final List<ChatMessage> messages;
  final Map<String, ChatMessage> originals;
  final String userCode, userRole, roomId;
  final bool isNews, filtered, loading, failed, writable;
  final AppThemeColorsAdapter colors;
  final ScrollController scrollController;
  final Key? Function(ChatMessage)? keyFor;
  final ValueChanged<ChatMessage> onMessageTap;
  final ValueChanged<ChatMessage>? onReply;
  final ValueChanged<String> onOpenImage;
  @override
  Widget build(BuildContext context) {
    final c = colors;
    if (loading && messages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (messages.isEmpty) {
      if (failed) return const SizedBox.shrink();
      final private = roomId.startsWith('d_') && userRole == 'student';
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 33,
                backgroundColor: c.primary.withValues(alpha: .12),
                child: Icon(
                  filtered
                      ? Icons.search_off_rounded
                      : isNews
                      ? Icons.campaign_outlined
                      : Icons.forum_outlined,
                  color: c.primary,
                  size: 31,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                filtered
                    ? 'لا توجد نتائج'
                    : isNews
                    ? 'لا توجد تبليغات'
                    : writable
                    ? 'ابدأ المحادثة'
                    : 'لا توجد رسائل بعد',
                style: TextStyle(
                  color: c.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                filtered
                    ? 'جرّب كلمة أخرى أو غيّر فلتر الصور.'
                    : private
                    ? 'اسأل فريق التصحيح عن درجتك أو أرفق صورة للسؤال.'
                    : isNews
                    ? 'ستظهر هنا آخر أخبار المنصة.'
                    : 'ستظهر الرسائل الجديدة هنا.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }
    return ChatMessagesList(
      keyFor: keyFor,
      messages: messages,
      newestFirst: filtered || isNews || !writable,
      originals: originals,
      roomId: roomId,
      userCode: userCode,
      userRole: userRole,
      isNews: isNews,
      colors: c,
      scrollController: scrollController,
      onMessageTap: onMessageTap,
      onReply: onReply,
      onOpenImage: onOpenImage,
    );
  }
}
