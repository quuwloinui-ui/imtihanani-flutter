import '../repositories/media_repository.dart';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/theme_provider.dart';
import '../models/exam_model.dart';
import '../core/utils/app_log.dart';

void showAppToast(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  if (!context.mounted) return;
  final c = context.read<ThemeProvider>().colors(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: isError ? c.no : c.ok,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
        margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        duration: const Duration(milliseconds: 2800),
      ),
    );
}

enum TagTone { primary, green, orange, red, neutral }

class StatusTag extends StatelessWidget {
  final String text;
  final TagTone tone;

  const StatusTag(this.text, {super.key, this.tone = TagTone.primary});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    Color bg;
    Color fg;
    switch (tone) {
      case TagTone.green:
        bg = c.okBg;
        fg = c.ok;
        break;
      case TagTone.orange:
        bg = c.warnBg;
        fg = c.warn;
        break;
      case TagTone.red:
        bg = c.noBg;
        fg = c.no;
        break;
      case TagTone.neutral:
        bg = c.bg;
        fg = c.muted;
        break;
      case TagTone.primary:
        bg = c.primarySoft;
        fg = c.primary;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

Widget examStatusTag(ExamStatus st) {
  switch (st) {
    case ExamStatus.up:
      return const StatusTag('قادم', tone: TagTone.orange);
    case ExamStatus.open:
      return const StatusTag('مفتوح الآن', tone: TagTone.green);
    case ExamStatus.end:
      return const StatusTag('منتهي', tone: TagTone.neutral);
  }
}

/// ذاكرة تخزين مؤقتة للصور المحمّلة بالكوكي لتجنب إعادة التحميل
class AuthImageCache {
  static int _session = 0;
  static int get generation => _session;
  static bool _protected(String path) =>
      const {'pic', 'img', 'cpic'}.contains(path.split('?').first);
  static final Map<String, Uint8List> _cache = {};

  static Uint8List? get(String path) => _cache[path];

  static Future<Uint8List> load(String path) async {
    if (_cache.containsKey(path)) return _cache[path]!;
    final session = _session;
    final bytes = await MediaRepository.instance.load(path);
    if (session != _session) throw StateError('انتهت جلسة الصورة');
    // Each access to an exam, answer sheet or message must be reauthorized.
    if (_protected(path)) return bytes;
    if (_cache.length > 80) {
      _cache.remove(_cache.keys.first);
    }
    _cache[path] = bytes;
    return bytes;
  }

  static void invalidate(String prefix) {
    _cache.removeWhere((k, _) => k.startsWith(prefix));
  }

  static void clear() {
    _session++;
    _cache.clear();
  }
}

class AuthImage extends StatefulWidget {
  final String apiPath;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  const AuthImage({
    super.key,
    required this.apiPath,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.borderRadius,
  });

  @override
  State<AuthImage> createState() => _AuthImageState();
}

class _AuthImageState extends State<AuthImage> {
  Uint8List? _bytes;
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AuthImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.apiPath != widget.apiPath) {
      _load();
    }
  }

  Future<void> _load() async {
    final path = widget.apiPath;
    final cached = AuthImageCache.get(path);
    if (cached != null) {
      if (mounted && widget.apiPath == path) {
        setState(() {
          _bytes = cached;
          _loading = false;
          _error = false;
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final data = await AuthImageCache.load(path);
      if (mounted && widget.apiPath == path) {
        setState(() {
          _bytes = data;
          _loading = false;
        });
      }
    } catch (e, st) {
      AppLog.error('status_tag', e, st);
      if (mounted && widget.apiPath == path) {
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    Widget child;
    if (_loading) {
      child = Container(
        width: widget.width ?? double.infinity,
        height: widget.height ?? 140,
        color: c.bg,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    } else if (_error || _bytes == null) {
      child = InkWell(
        onTap: _load,
        child: Container(
          width: widget.width ?? double.infinity,
          height: widget.height ?? 120,
          color: c.bg,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(12),
          child: Text(
            'تعذّر تحميل هذه الصورة — اضغط لإعادة المحاولة',
            style: TextStyle(color: c.muted, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      child = Image.memory(
        _bytes!,
        fit: widget.fit,
        width: widget.width,
        height: widget.height,
      );
    }
    if (widget.borderRadius != null) {
      return ClipRRect(borderRadius: widget.borderRadius!, child: child);
    }
    return child;
  }
}
