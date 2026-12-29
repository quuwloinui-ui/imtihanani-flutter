import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/navigation/app_nav.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/image_helper.dart';
import '../../models/chat_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../widgets/fullscreen_viewer.dart';
import '../../widgets/status_tag.dart';
import 'chat_screen_controller.dart';
import 'widgets/chat_actions.dart';
import 'widgets/chat_colors.dart';
import 'widgets/chat_screen_view.dart';
import 'widgets/chat_sheets.dart';
import 'widgets/chat_widgets.dart';

class ChatScreen extends StatelessWidget {
  final String? initialRoomId;
  const ChatScreen({super.key, this.initialRoomId});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    // Never keep a previous account's messages, draft or attachment on sign-in.
    return _ChatSession(
      key: ValueKey((user.code, user.role, initialRoomId)),
      initialRoomId: initialRoomId,
    );
  }
}

class _ChatSession extends StatefulWidget {
  final String? initialRoomId;
  const _ChatSession({super.key, this.initialRoomId});
  @override
  State<_ChatSession> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<_ChatSession> with WidgetsBindingObserver {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController(keepScrollOffset: false);
  final _focus = FocusNode();
  final _picker = ImagePicker();
  late final ChatScreenController _controller;
  // Session only. No messages or images are persisted to disk.
  final _drafts = <String, ({String text, String reply})>{};
  String _replyId = '';
  Uint8List? _preview;
  bool _picking = false;
  bool get _busy => _controller.sending || _picking;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user!;
    _controller = ChatScreenController(
      role: user.role,
      userCode: user.code,
      initialRoomId: widget.initialRoomId,
      chatProvider: context.read<ChatProvider>(),
      onError: _showError,
      onScrollToBottom: () {
        if (mounted && _scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
      },
    );
    WidgetsBinding.instance.addObserver(this);
    unawaited(_controller.loadRooms());
  }

  bool _current = true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _current =
        ModalRoute.isCurrentOf(context) != false &&
        TickerMode.valuesOf(context).enabled;
    final state = WidgetsBinding.instance.lifecycleState;
    _controller.setVisible(
      _current && (state == null || state == AppLifecycleState.resumed),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.setVisible(_current && state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _focus.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (mounted) showAppToast(context, message, isError: true);
  }

  void _rememberDraft() {
    if (_controller.editingId.isNotEmpty) return;
    if (_inputCtrl.text.isEmpty && _replyId.isEmpty) {
      _drafts.remove(_controller.roomId);
    } else {
      _drafts[_controller.roomId] = (text: _inputCtrl.text, reply: _replyId);
    }
  }

  void _restore(String room) {
    final draft = _drafts.remove(room);
    _inputCtrl.text = draft?.text ?? '';
    _replyId = draft?.reply ?? '';
  }

  Future<void> _send() async {
    if (_busy || !_controller.canWrite) return;
    final room = _controller.roomId;
    final editing = _controller.editingId.isNotEmpty;
    final text = _inputCtrl.text;
    if (text.length > (room == 'news' ? 1500 : 1000)) {
      _showError('النص طويل، اختصر الرسالة قبل إرسالها.');
      return;
    }
    final sent = await _controller.sendText(
      text,
      replyTo: editing ? '' : _replyId,
      image: _preview == null || editing ? '' : base64Encode(_preview!),
    );
    if (!mounted || !sent || _controller.roomId != room) return;
    setState(() {
      if (editing) {
        _restore(room);
      } else {
        _inputCtrl.clear();
        _replyId = '';
        _preview = null;
      }
    });
  }

  Future<void> _pickImage() async {
    if (_busy ||
        !_controller.canWrite ||
        _controller.roomId == 'news' ||
        _controller.editingId.isNotEmpty) {
      return;
    }
    setState(() => _picking = true);
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (!mounted || file == null) return;
      final encoded = await compute(
        ImageHelper.compressChatImageBase64,
        await file.readAsBytes(),
      );
      if (mounted) setState(() => _preview = base64Decode(encoded));
    } catch (_) {
      _showError('تعذّر تجهيز الصورة. اختر صورة أخرى.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _openRoomPicker() async {
    if (_busy) return;
    _focus.unfocus();
    await openChatRoomPicker(
      context: context,
      rooms: _controller.rooms,
      selectedRoomId: _controller.roomId,
      chatProvider: context.read<ChatProvider>(),
      onSelected: (room) {
        if (!mounted || _busy || room.id == _controller.roomId) return;
        _rememberDraft();
        _preview = null;
        _restore(room.id);
        unawaited(_controller.selectRoom(room));
      },
    );
  }

  void _reply(ChatMessage message) {
    if (_busy || !_controller.canWrite || _controller.editingId.isNotEmpty) {
      return;
    }
    setState(() => _replyId = message.id);
    _focus.requestFocus();
  }

  Future<void> _openMsgActions(ChatMessage message) async {
    final user = context.read<AuthProvider>().user;
    if (user == null || _busy) return;
    final room = _controller.roomId;
    final writable = _controller.canWrite && _controller.editingId.isEmpty;
    await openChatMessageActions(
      context: context,
      message: message,
      roomId: room,
      userCode: user.code,
      userRole: user.role,
      canWrite: writable,
      onReact: (reaction) => _controller.react(message, reaction),
      onReply: () => _reply(message),
      onEdit: () {
        _rememberDraft();
        _controller.editMessage(message, (text) => _inputCtrl.text = text);
        _focus.requestFocus();
      },
      onHistory: () async {
        final history = await _controller.editHistory(message.id);
        if (mounted && history != null && _controller.roomId == room) {
          await showChatHistory(context: context, history: history);
        }
      },
      onDelete: () async {
        if (!await confirmMessageRemoval(context, isNews: room == 'news') ||
            !mounted ||
            room != _controller.roomId) {
          return;
        }
        if (room == 'news') {
          await _controller.deleteNews(message);
        } else {
          await _controller.deleteMessage(message);
        }
      },
    );
  }

  Future<void> _clearRoom() async {
    final room = _controller.roomId;
    await clearChatRoom(
      context: context,
      roomId: room,
      clearOperation: () => _controller.clearRoom(room),
      onCleared: () {
        if (_controller.roomId == room) {
          unawaited(_controller.refreshMessages());
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final theme = context.watch<ThemeProvider>().colors(context);
      final user = context.watch<AuthProvider>().user;
      if (user == null) return const SizedBox.shrink();
      final chatProvider = context.watch<ChatProvider>();
      final roomId = _controller.roomId;
      final isNews = roomId == 'news';
      final current = _controller.currentRoom;
      final canClear =
          AppConstants.isManager(user.role) &&
          !isNews &&
          (roomId != 'staff' || AppConstants.isFullAdmin(user.role));
      if (_controller.loadingRooms) {
        return const Center(child: CircularProgressIndicator());
      }
      if (current == null) {
        return Center(
          child: OutlinedButton.icon(
            onPressed: _controller.loadRooms,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('إعادة تحميل المحادثات'),
          ),
        );
      }
      final editing = _controller.editingId.isNotEmpty;
      final quote = _controller.messages
          .where((m) => m.id == _replyId)
          .firstOrNull;
      final colors = AppThemeColorsAdapter(
        primary: theme.primary,
        surface: theme.surface,
        border: theme.border,
        onPrimary: theme.onPrimary,
        muted: theme.muted,
        text: theme.text,
        background: theme.bg,
        warning: theme.warn,
        error: theme.error,
      );
      return ChatScreenView(
        key: ValueKey(roomId),
        room: current,
        writable: _controller.canWrite,
        unreadCount: chatProvider.totalUnread,
        userCode: user.code,
        userRole: user.role,
        messages: _controller.messages,
        colors: colors,
        scrollController: _scrollCtrl,
        loading: _controller.loadingMessages,
        failed: _controller.messageLoadFailed,
        onRetry: () => _controller.refreshMessages(),
        onRoomTap: _openRoomPicker,
        onClear: canClear && !_busy ? _clearRoom : null,
        onRead: !isNews && !_controller.messageLoadFailed
            ? _controller.acknowledgeVisible
            : null,
        onMessageTap: _openMsgActions,
        onReply: !isNews && _controller.canWrite && !editing && !_busy
            ? _reply
            : null,
        onOpenImage: (id) => AppNav.push(
          context,
          FullscreenViewer(
            items: [
              ViewerPageItem(apiPath: 'cpic?id=${Uri.encodeComponent(id)}'),
            ],
          ),
          fullscreenDialog: true,
        ),
        composer: ChatComposer(
          controller: _inputCtrl,
          isNews: isNews,
          editing: editing,
          writable: _controller.canWrite,
          focus: _focus,
          busy: _busy,
          color: theme.muted,
          preview: editing ? null : _preview,
          onRemovePhoto: () => setState(() => _preview = null),
          hasReply: !editing && _replyId.isNotEmpty,
          reply: quote,
          onCancelReply: () => setState(() => _replyId = ''),
          onSend: _send,
          onSendImage: _pickImage,
          onCancelEdit: () {
            _restore(roomId);
            _controller.cancelEditing();
          },
        ),
      );
    },
  );
}
