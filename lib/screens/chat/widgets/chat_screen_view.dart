import 'package:material_ui/material_ui.dart';

import '../../../models/chat_model.dart';
import 'chat_body.dart';
import 'chat_read_viewport.dart';
import 'chat_colors.dart';
import 'chat_tools.dart';
import 'chat_widgets.dart';

class ChatScreenView extends StatefulWidget {
  const ChatScreenView({
    super.key,
    required this.room,
    required this.writable,
    required this.unreadCount,
    required this.userCode,
    required this.userRole,
    required this.messages,
    required this.colors,
    required this.scrollController,
    required this.loading,
    required this.failed,
    required this.onRetry,
    required this.onRoomTap,
    this.onClear,
    this.onRead,
    required this.onMessageTap,
    this.onReply,
    required this.onOpenImage,
    required this.composer,
  });
  final ChatRoom room;
  final bool writable;
  final int unreadCount;
  final String userCode, userRole;
  final List<ChatMessage> messages;
  final AppThemeColorsAdapter colors;
  final ScrollController scrollController;
  final bool loading, failed;
  final Future<void> Function() onRetry;
  final VoidCallback onRoomTap;
  final VoidCallback? onClear;
  final ReadBatch? onRead;
  final ValueChanged<ChatMessage> onMessageTap;
  final ValueChanged<ChatMessage>? onReply;
  final ValueChanged<String> onOpenImage;
  final Widget composer;
  @override
  State<ChatScreenView> createState() => _ChatScreenViewState();
}

class _ChatScreenViewState extends State<ChatScreenView> {
  bool _searching = false;
  bool _onlyImages = false;
  String _query = '';

  bool _away = false;
  bool _new = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_scroll);
  }

  void _scroll() {
    final controller = widget.scrollController;
    if (!mounted || _searching || controller.positions.length != 1) return;
    final away = controller.offset > 140;
    if (away != _away) {
      setState(() {
        _away = away;
        if (!away) _new = false;
      });
    }
  }

  @override
  void didUpdateWidget(ChatScreenView old) {
    super.didUpdateWidget(old);
    if (old.scrollController != widget.scrollController) {
      old.scrollController.removeListener(_scroll);
      widget.scrollController.addListener(_scroll);
    }
    if (widget.messages.isEmpty) {
      _away = false;
      _new = false;
    }
    if (_away &&
        old.messages.isNotEmpty &&
        widget.messages.isNotEmpty &&
        widget.messages.last.at > old.messages.last.at) {
      _new = true;
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_scroll);
    super.dispose();
  }

  void _latest() {
    final controller = widget.scrollController;
    if (!controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpTo(0);
    } else {
      controller.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _toggleSearch() {
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = !_searching;
      _away = false;
      _new = false;
      _query = '';
      _onlyImages = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final news = widget.room.id == 'news';
    final filtered = _query.isNotEmpty || _onlyImages;
    final messages = filtered
        ? widget.messages
              .where(
                (m) =>
                    (!_onlyImages || m.img.isNotEmpty) &&
                    (_query.isEmpty ||
                        chatSearchKey('${m.senderName} ${m.text}')
                            .contains(_query)),
              )
              .toList()
        : widget.messages;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: LayoutBuilder(
          builder: (context, box) => Column(
            children: [
              if (_searching)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          autofocus: true,
                          onChanged: (text) =>
                              setState(() => _query = chatSearchKey(text)),
                          decoration: InputDecoration(
                            hintText: 'ابحث في الرسائل الأخيرة',
                            hintStyle: TextStyle(
                              fontSize: 12.5,
                              color: c.muted,
                            ),
                            fillColor: c.surface,
                            filled: true,
                            isDense: true,
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 21,
                            ),
                          ),
                        ),
                      ),
                      if (!news)
                        IconButton(
                          tooltip: 'الصور فقط',
                          onPressed: () =>
                              setState(() => _onlyImages = !_onlyImages),
                          icon: Icon(
                            _onlyImages
                                ? Icons.photo_library_rounded
                                : Icons.photo_library_outlined,
                            color: _onlyImages ? c.primary : c.muted,
                          ),
                        ),
                      IconButton(
                        tooltip: 'إغلاق البحث',
                        onPressed: _toggleSearch,
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                )
              else if (box.maxHeight > 210)
                ChatRoomHeader(
                  roomName: displayRoomName(widget.room.name),
                  roomId: widget.room.id,
                  unreadCount: widget.unreadCount,
                  colors: c,
                  onTap: widget.onRoomTap,
                  onSearch: _toggleSearch,
                  onLatest: _away ? _latest : null,
                  hasNew: _new,
                  newestFirst: news || !widget.writable,
                  onClear: widget.onClear,
                ),
              if (widget.failed)
                TextButton.icon(
                  onPressed: widget.onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('تعذّر التحديث، أعد المحاولة'),
                ),
              if (filtered && messages.isNotEmpty && box.maxHeight > 180)
                Text(
                  'عدد النتائج ${messages.length}',
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              Expanded(
                child: ChatReadViewport(
                  key: ValueKey((
                    widget.room.id,
                    widget.userCode,
                    _searching,
                    _query,
                    _onlyImages,
                  )),
                  room: widget.room.id,
                  messages: messages,
                  onRead: widget.onRead,
                  builder: (keyFor) => ChatBody(
                    keyFor: keyFor,
                    messages: messages,
                    originals: {
                      for (final item in widget.messages) item.id: item,
                    },
                    userCode: widget.userCode,
                    userRole: widget.userRole,
                    roomId: widget.room.id,
                    isNews: news,
                    colors: c,
                    filtered: filtered,
                    writable: widget.writable,
                    loading: widget.loading,
                    failed: widget.failed,
                    scrollController: widget.scrollController,
                    onMessageTap: (m) {
                      if (_searching) _toggleSearch();
                      widget.onMessageTap(m);
                    },
                    onReply: _searching ? null : widget.onReply,
                    onOpenImage: widget.onOpenImage,
                  ),
                ),
              ),
              if (!_searching)
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: box.maxHeight * .60),
                  child: SingleChildScrollView(
                    reverse: true,
                    child: widget.composer,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
