import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../models/chat_model.dart';

typedef ReadBatch = Future<bool> Function(
  String room,
  List<ChatMessage> visible,
);
typedef _Revision = (String, int);

/// Tracks actual bubble bounds, not lazy-list construction or the unread badge.
/// One dwell timer and one request per batch, regardless of the page size.
class ChatReadViewport extends StatefulWidget {
  const ChatReadViewport({
    super.key,
    required this.room,
    required this.messages,
    required this.onRead,
    required this.builder,
  });

  final String room;
  final List<ChatMessage> messages;
  final ReadBatch? onRead;
  final Widget Function(Key? Function(ChatMessage)) builder;

  @override
  State<ChatReadViewport> createState() => _ChatReadViewportState();
}

class _ChatReadViewportState extends State<ChatReadViewport>
    with WidgetsBindingObserver {
  final _anchors = <_Revision, GlobalKey>{};
  final _sent = <_Revision>{};
  Timer? _timer;
  bool _scrolling = false;
  bool _active = false;
  bool _queued = false;
  bool _sending = false;
  int _retries = 0;

  _Revision _revision(ChatMessage m) => (m.id, m.ed ?? 0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    if (state == AppLifecycleState.resumed) _schedule();
  }

  bool get _canRead {
    final state = WidgetsBinding.instance.lifecycleState;
    return mounted &&
        _active &&
        !_scrolling &&
        !_sending &&
        (state == null || state == AppLifecycleState.resumed);
  }

  void _schedule() {
    if (_queued || !_canRead || _anchors.isEmpty) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!_canRead) return;
      _timer?.cancel();
      final visible = _visible().map(_revision).toSet();
      if (visible.isEmpty) return;
      _timer = Timer(const Duration(milliseconds: 480), () => _send(visible));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Iterable<ChatMessage> _visible() sync* {
    final viewport = context.findRenderObject();
    if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) {
      return;
    }
    final bounds = Offset.zero & viewport.size;
    if (bounds.isEmpty) return;
    for (final message in widget.messages) {
      final revision = _revision(message);
      if (_sent.contains(revision)) continue;
      final box = _anchors[revision]?.currentContext?.findRenderObject();
      if (box is! RenderBox ||
          !box.attached ||
          !box.hasSize ||
          box.size.isEmpty) {
        continue;
      }
      final rect =
          box.localToGlobal(Offset.zero, ancestor: viewport) & box.size;
      final shown = rect.intersect(bounds);
      if (shown.width >= rect.width * .7 &&
          shown.height >= math.min(rect.height, bounds.height) * .65) {
        yield message;
      }
    }
  }

  Future<void> _send(Set<_Revision> candidates) async {
    if (!_canRead || widget.onRead == null) return;
    final batch = _visible()
        .where((m) => candidates.contains(_revision(m)))
        .take(30)
        .toList();
    if (batch.isEmpty) return;
    _sending = true;
    final ok = await widget.onRead!(widget.room, batch);
    if (!mounted) return;
    _sending = false;
    if (ok) {
      _sent.addAll(batch.map(_revision));
      _retries = 0;
      _schedule();
    } else if (_canRead && _retries < 3) {
      _timer = Timer(Duration(seconds: 2 << _retries++), _schedule);
    }
  }

  @override
  Widget build(BuildContext context) {
    _active =
        ModalRoute.isCurrentOf(context) != false &&
        TickerMode.valuesOf(context).enabled &&
        widget.onRead != null;
    final current = widget.messages
        .where((m) => m.canAck)
        .map(_revision)
        .toSet();
    _sent.retainAll(current);
    _anchors.removeWhere((k, _) => !current.contains(k));
    for (final key in current) {
      _anchors.putIfAbsent(key, () => GlobalKey());
    }
    if (!_active) _timer?.cancel();
    _schedule();
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _schedule();
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.depth != 0) return false;
          if (notification is ScrollStartNotification) {
            _scrolling = true;
            _timer?.cancel();
          } else if (notification is ScrollEndNotification) {
            _scrolling = false;
            _schedule();
          }
          return false;
        },
        child: widget.builder((message) => _anchors[_revision(message)]),
      ),
    );
  }
}
