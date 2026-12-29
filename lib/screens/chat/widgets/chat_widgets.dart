import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../models/chat_model.dart';
import '../../../widgets/status_tag.dart';
import 'chat_colors.dart';
import 'chat_tools.dart';

class ChatRoomHeader extends StatelessWidget {
  const ChatRoomHeader({
    super.key,
    required this.roomName,
    required this.unreadCount,
    required this.colors,
    required this.onTap,
    this.roomId = '',
    this.onSearch,
    this.onLatest,
    this.hasNew = false,
    this.newestFirst = false,
    this.onClear,
  });
  final String roomName, roomId;
  final int unreadCount;
  final AppThemeColorsAdapter colors;
  final VoidCallback onTap;
  final VoidCallback? onSearch, onClear, onLatest;
  final bool hasNew, newestFirst;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final tint = roomId == 'news' ? c.warning : c.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
      child: Material(
        borderRadius: BorderRadius.circular(21),
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
                  child: Row(
                    children: [
                      Container(
                        height: 39,
                        width: 39,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          color: tint.withValues(alpha: .14),
                        ),
                        child: Icon(roomIcon(roomId), size: 22, color: tint),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              roomName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.text,
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                            Text(
                              'تبديل المحادثة',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (unreadCount > 0)
                        StatusTag(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          tone: TagTone.red,
                        ),
                      Icon(Icons.expand_more_rounded, color: c.muted, size: 20),
                    ],
                  ),
                ),
              ),
            ),
            if (onLatest != null)
              IconButton(
                tooltip: hasNew ? 'رسائل جديدة' : 'الأحدث',
                onPressed: onLatest,
                icon: Badge(
                  isLabelVisible: hasNew,
                  child: Icon(
                    newestFirst
                        ? Icons.arrow_circle_up_rounded
                        : Icons.arrow_circle_down_rounded,
                    color: c.primary,
                    size: 26,
                  ),
                ),
              ),
            if (onSearch != null)
              IconButton(
                tooltip: 'بحث في الرسائل',
                onPressed: onSearch,
                icon: Icon(Icons.search_rounded, color: c.text, size: 23),
              ),
            if (onClear != null)
              PopupMenuButton<String>(
                tooltip: 'خيارات المحادثة',
                icon: const Icon(Icons.more_horiz_rounded),
                onSelected: (_) => onClear!(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'clear',
                    child: Text(
                      'حذف المحادثة',
                      style: TextStyle(color: c.error),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class ChatMessagesList extends StatelessWidget {
  const ChatMessagesList({
    super.key,
    required this.scrollController,
    required this.messages,
    required this.originals,
    required this.newestFirst,
    required this.roomId,
    required this.userCode,
    required this.userRole,
    required this.isNews,
    required this.colors,
    this.keyFor,
    required this.onMessageTap,
    required this.onOpenImage,
    this.onReply,
  });
  final ScrollController scrollController;
  final List<ChatMessage> messages;
  final bool newestFirst;
  final Map<String, ChatMessage> originals;
  final String roomId, userCode, userRole;
  final bool isNews;
  final AppThemeColorsAdapter colors;
  final Key? Function(ChatMessage)? keyFor;
  final ValueChanged<ChatMessage> onMessageTap;
  final ValueChanged<String> onOpenImage;
  final ValueChanged<ChatMessage>? onReply;

  String _day(DateTime date) {
    final today = DateUtils.dateOnly(DateTime.now());
    if (DateUtils.isSameDay(date, today)) return 'اليوم';
    if (DateUtils.isSameDay(date, DateUtils.addDaysToDate(today, -1))) {
      return 'أمس';
    }
    return '${date.day} / ${date.month} / ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final c = colors;
    // Feeds and search start at the top. Conversations open at the composer.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mineColor = Color.lerp(
      c.primary,
      c.onPrimary.computeLuminance() > .5 ? Colors.black : Colors.white,
      dark ? .19 : .16,
    )!;
    final senderColor = Color.lerp(c.primary, c.text, dark ? .27 : .21)!;
    return ListView.builder(
      controller: scrollController,
      reverse: !newestFirst,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final i = messages.length - 1 - index;
        final m = messages[i];
        final previousIndex = i + (newestFirst ? 1 : -1);
        final previous = previousIndex >= messages.length || previousIndex < 0
            ? null
            : messages[previousIndex];
        final when = DateTime.fromMillisecondsSinceEpoch(m.at);
        final newDay =
            previous == null ||
            !DateUtils.isSameDay(
              when,
              DateTime.fromMillisecondsSinceEpoch(previous.at),
            );
        final mine =
            !isNews && m.senderCode.toLowerCase() == userCode.toLowerCase();
        final start =
            newDay ||
            previous.senderCode != m.senderCode ||
            (m.at - previous.at).abs() > 300000 ||
            isNews;
        final fg = mine ? c.onPrimary : c.text;
        final meta = mine ? fg : c.muted;
        final name = m.senderName.trim().isEmpty ? 'الإدارة' : m.senderName;
        final at =
            '${when.hour % 12 == 0 ? 12 : when.hour % 12}:${when.minute.toString().padLeft(2, '0')} ${when.hour >= 12 ? 'م' : 'ص'}';
        final bubble = GestureDetector(
          key: !mine && !isNews && m.canAck ? keyFor?.call(m) : null,
          behavior: HitTestBehavior.opaque,
          onTap: () => onMessageTap(m),
          onLongPress: () => onMessageTap(m),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 9),
            decoration: BoxDecoration(
              color: mine ? mineColor : c.surface,
              borderRadius: isNews
                  ? BorderRadius.circular(22)
                  : BorderRadiusDirectional.only(
                      topStart: const Radius.circular(21),
                      topEnd: const Radius.circular(21),
                      bottomStart: Radius.circular(mine ? 6 : 21),
                      bottomEnd: Radius.circular(mine ? 21 : 6),
                    ),
              boxShadow: Theme.of(context).brightness == Brightness.light
                  ? const [
                      BoxShadow(
                        color: Color(0x09000000),
                        offset: Offset(0, 2),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!mine && start) ...[
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      if (isNews)
                        Icon(
                          Icons.campaign_outlined,
                          color: c.primary,
                          size: 18,
                        ),
                      Text(
                        name,
                        style: TextStyle(
                          color: senderColor,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (!isNews && m.senderRole != 'student')
                        Text(
                          AppConstants.roleLabel(m.senderRole),
                          style: TextStyle(
                            color: c.muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
                if (m.replyTo.isNotEmpty) ...[
                  ChatQuote(original: originals[m.replyTo], insideMine: mine),
                  const SizedBox(height: 6),
                ],
                if (m.img.isNotEmpty) ...[
                  GestureDetector(
                    onTap: () => onOpenImage(m.img),
                    child: AuthImage(
                      key: ValueKey(m.img),
                      apiPath: 'cpic?id=${Uri.encodeComponent(m.img)}',
                      fit: BoxFit.cover,
                      height: 172,
                      width: 244,
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  if (m.text.isNotEmpty) const SizedBox(height: 6),
                ],
                if (m.text.isNotEmpty)
                  Text(
                    m.text,
                    style: TextStyle(
                      color: fg,
                      fontSize: 14.5,
                      height: 1.75,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (m.at > 0)
                      Text(
                        at,
                        style: TextStyle(
                          fontSize: 11,
                          color: meta,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    if (m.wasEdited)
                      Text(
                        'معدّلة',
                        style: TextStyle(fontSize: 11, color: meta),
                      ),
                    if (mine)
                      Icon(
                        m.read ? Icons.done_all_rounded : Icons.check_rounded,
                        size: 18,
                        color: meta,
                        semanticLabel: !m.read
                            ? 'أُرسلت'
                            : roomId.startsWith('d_')
                            ? 'قُرئت'
                            : 'قرأها عضو آخر على الأقل',
                      ),
                    for (final entry in m.rx.entries)
                      if (AppConstants.reactionEmojis[entry.key]
                          case final emoji?)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.background,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: m.myRx == entry.key ? c.warning : c.border,
                            ),
                          ),
                          child: Text(
                            '$emoji ${entry.value}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: c.text,
                              fontFamilyFallback: const ['ChatEmoji'],
                            ),
                          ),
                        ),
                  ],
                ),
              ],
            ),
          ),
        );
        return Column(
          key: ValueKey(m.id),
          children: [
            if (newDay && m.at > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _day(when),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: c.muted,
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.only(top: start ? 10 : 4),
              child: Row(
                mainAxisAlignment: mine
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.end,
                children: [
                  if (!mine && !isNews) const SizedBox(width: 36),
                  if (isNews)
                    Expanded(child: bubble)
                  else
                    Flexible(
                      flex: 6,
                      child: onReply == null
                          ? bubble
                          : Dismissible(
                              key: ValueKey('reply-${m.id}'),
                              direction: DismissDirection.startToEnd,
                              dismissThresholds: const {
                                DismissDirection.startToEnd: .28,
                              },
                              confirmDismiss: (_) async {
                                onReply!(m);
                                return false;
                              },
                              background: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Icon(
                                  Icons.reply_rounded,
                                  color: c.primary,
                                ),
                              ),
                              child: bubble,
                            ),
                    ),
                  if (mine) const SizedBox(width: 36),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class ChatComposer extends StatelessWidget {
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
    required this.focus,
    required this.busy,
    required this.preview,
    required this.onRemovePhoto,
    required this.hasReply,
    required this.reply,
    required this.onCancelReply,
  });
  final TextEditingController controller;
  final bool isNews, editing, writable, busy, hasReply;
  final Uint8List? preview;
  final FocusNode focus;
  final ChatMessage? reply;
  final Color color;
  final VoidCallback onSend,
      onSendImage,
      onCancelEdit,
      onRemovePhoto,
      onCancelReply;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    if (!writable) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline_rounded, size: 16, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                isNews
                    ? 'التبليغات من الإدارة للقراءة فقط'
                    : 'للقراءة فقط، يمكنك التفاعل مع رسائل الفريق.',
                style: TextStyle(color: color, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
    }
    final bytes = preview;
    final max = isNews ? 1500 : 1000;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Material(
        color: theme.surface,
        borderRadius: BorderRadius.circular(26),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (editing)
                Row(
                  children: [
                    const SizedBox(width: 10),
                    Icon(Icons.edit_outlined, color: theme.primary, size: 19),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'تعديل الرسالة',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: busy ? null : onCancelEdit,
                      child: const Text(AppStrings.cancel),
                    ),
                  ],
                ),
              if (hasReply)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 2),
                  child: ChatQuote(
                    original: reply,
                    onDismiss: busy ? null : onCancelReply,
                  ),
                ),
              if (bytes != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 5, 8, 4),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          bytes,
                          width: 56,
                          height: 56,
                          cacheWidth: 140,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'صورة مرفقة',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'إلغاء الصورة',
                        onPressed: busy ? null : onRemovePhoto,
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (!isNews && !editing) ...[
                    IconButton(
                      tooltip: bytes == null ? 'إرفاق صورة' : 'استبدال الصورة',
                      onPressed: busy ? null : onSendImage,
                      icon: Icon(
                        Icons.add_photo_alternate_outlined,
                        color: color,
                      ),
                    ),
                  ],
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focus,
                      readOnly: busy,
                      maxLength: max,
                      minLines: 1,
                      maxLines: 4,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: theme.onSurface,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: false,
                        hintText: isNews
                            ? 'اكتب تبليغاً يصل للجميع…'
                            : bytes == null
                            ? 'اكتب رسالة…'
                            : 'أضف تعليقاً…',
                        hintStyle: TextStyle(color: color, fontSize: 13.5),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 12,
                        ),
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (context, value, _) {
                      final ready =
                          !busy &&
                          (value.text.trim().isNotEmpty ||
                              bytes != null ||
                              editing);
                      return IconButton.filled(
                        tooltip: editing
                            ? AppStrings.save
                            : isNews
                            ? 'نشر'
                            : AppStrings.send,
                        style: IconButton.styleFrom(
                          backgroundColor: ready
                              ? theme.primary
                              : theme.primaryContainer,
                          disabledBackgroundColor: theme.primaryContainer,
                          minimumSize: const Size.square(44),
                        ),
                        onPressed: ready ? onSend : null,
                        icon: busy
                            ? SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: theme.primary,
                                ),
                              )
                            : Icon(
                                editing
                                    ? Icons.check_rounded
                                    : Icons.arrow_upward_rounded,
                                color: ready ? theme.onPrimary : theme.primary,
                              ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
