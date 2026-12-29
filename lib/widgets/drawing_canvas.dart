import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;

import '../core/theme/app_theme.dart';
import '../models/submission_model.dart';
import 'status_tag.dart';
import '../core/utils/app_log.dart';

enum DrawTool { hand, pen, eraser, check, cross }

class UndoEntry {
  final List<DrawStroke> targetList;
  final String snapshotJson;
  UndoEntry(this.targetList, this.snapshotJson);
}

class StrokePainter extends CustomPainter {
  final List<DrawStroke> strokes;

  StrokePainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    if (strokes.isEmpty || size.width <= 0) return;
    final k = size.width / 1000.0;
    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final paint = Paint()
        ..color = AppTheme.isValidHex(s.colorHex)
            ? AppTheme.hexToColor(s.colorHex)
            : const Color(0xFFE11D48)
        ..strokeWidth = s.width * k * 1.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final path = Path()..moveTo(s.points[0] * k, s.points[1] * k);
      if (s.points.length < 4) {
        path.lineTo(s.points[0] * k + 0.1, s.points[1] * k);
      } else {
        for (int i = 2; i + 1 < s.points.length; i += 2) {
          path.lineTo(s.points[i] * k, s.points[i + 1] * k);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant StrokePainter oldDelegate) => true;
}

class AnnotatedPageWidget extends StatefulWidget {
  final String apiPath;
  final List<DrawStroke> strokes;
  final bool editable;
  final Uint8List? initialBytes;
  final DrawTool tool;
  final Color inkColor;
  final double strokeWidth;
  final double zoom;
  final VoidCallback? onStrokesChanged;
  final void Function(List<DrawStroke> list, String snapshot)? onPushUndo;

  const AnnotatedPageWidget({
    super.key,
    required this.apiPath,
    required this.strokes,
    this.editable = false,
    this.initialBytes,
    this.tool = DrawTool.hand,
    this.inkColor = const Color(0xFFE11D48),
    this.strokeWidth = 3.0,
    this.zoom = 1.0,
    this.onStrokesChanged,
    this.onPushUndo,
  });

  @override
  State<AnnotatedPageWidget> createState() => _AnnotatedPageWidgetState();
}

class _AnnotatedPageWidgetState extends State<AnnotatedPageWidget> {
  Uint8List? _bytes;
  double? _aspectRatio;
  bool _loading = true;
  bool _error = false;
  DrawStroke? _activeStroke;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AnnotatedPageWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.apiPath != widget.apiPath) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    final path = widget.apiPath;
    try {
      final data = widget.initialBytes ?? await AuthImageCache.load(path);
      final buffer = await ui.ImmutableBuffer.fromUint8List(data);
      late double ratio;
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        try {
          ratio = descriptor.width / descriptor.height;
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
      if (mounted && widget.apiPath == path) {
        setState(() {
          _bytes = data;
          _aspectRatio = ratio;
          _loading = false;
        });
      }
    } catch (e, st) {
      AppLog.error('drawing_canvas', e, st);
      if (mounted && widget.apiPath == path) {
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  Offset _toNorm(Offset local, Size size) {
    return Offset(
      (local.dx / size.width * 1000.0).roundToDouble(),
      (local.dy / size.width * 1000.0).roundToDouble(),
    );
  }

  void _eraseAt(double x, double y) {
    final before = widget.strokes.length;
    for (int i = widget.strokes.length - 1; i >= 0; i--) {
      final p = widget.strokes[i].points;
      for (int j = 0; j < p.length; j += 2) {
        if ((p[j] - x).abs() < 16 && (p[j + 1] - y).abs() < 16) {
          widget.strokes.removeAt(i);
          break;
        }
      }
    }
    if (widget.strokes.length != before) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_error || _bytes == null || _aspectRatio == null) {
      return InkWell(
        onTap: _load,
        child: const SizedBox(
          height: 120,
          child: Center(
            child: Text('تعذّر تحميل هذه الصفحة — اضغط لإعادة المحاولة'),
          ),
        ),
      );
    }

    final canDraw = widget.editable && widget.tool != DrawTool.hand;

    return AspectRatio(
      aspectRatio: _aspectRatio!,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: canDraw
                ? (d) {
                    widget.onPushUndo?.call(
                      widget.strokes,
                      jsonEncode(
                        widget.strokes.map((e) => e.toJson()).toList(),
                      ),
                    );
                    final pt = _toNorm(d.localPosition, size);
                    if (widget.tool == DrawTool.pen) {
                      _activeStroke = DrawStroke(
                        colorHex: AppTheme.colorToHex(widget.inkColor),
                        width: widget.strokeWidth,
                        points: [pt.dx, pt.dy],
                      );
                      widget.strokes.add(_activeStroke!);
                      setState(() {});
                    } else {
                      _eraseAt(pt.dx, pt.dy);
                    }
                  }
                : null,
            onPanUpdate: canDraw
                ? (d) {
                    final pt = _toNorm(d.localPosition, size);
                    if (widget.tool == DrawTool.pen && _activeStroke != null) {
                      final l = _activeStroke!.points;
                      if ((pt.dx - l[l.length - 2]).abs() +
                              (pt.dy - l[l.length - 1]).abs() >=
                          2) {
                        l.addAll([pt.dx, pt.dy]);
                        setState(() {});
                      }
                    } else if (widget.tool == DrawTool.eraser) {
                      _eraseAt(pt.dx, pt.dy);
                    }
                  }
                : null,
            onPanEnd: canDraw
                ? (_) {
                    _activeStroke = null;
                    widget.onStrokesChanged?.call();
                  }
                : null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(_bytes!, fit: BoxFit.fill),
                CustomPaint(painter: StrokePainter(widget.strokes)),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// دمج الصورة الأساسية مع الرسومات لإرسالها كـ JPEG إلى الخادم
Future<Uint8List> renderAnnotatedPageJpeg(
  Uint8List baseBytes,
  List<DrawStroke> strokes,
) async {
  final codec = await ui.instantiateImageCodec(baseBytes);
  final frame = await codec.getNextFrame();
  final baseImg = frame.image;
  final w = baseImg.width;
  final h = baseImg.height;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
  );
  canvas.drawImage(baseImg, Offset.zero, Paint());
  StrokePainter(strokes).paint(canvas, Size(w.toDouble(), h.toDouble()));
  final picture = recorder.endRecording();
  final rendered = await picture.toImage(w, h);
  final byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
  baseImg.dispose();
  rendered.dispose();

  final pngBytes = byteData!.buffer.asUint8List();
  final decoded = img.decodePng(pngBytes);
  if (decoded == null) return pngBytes;
  return Uint8List.fromList(img.encodeJpg(decoded, quality: 80));
}
