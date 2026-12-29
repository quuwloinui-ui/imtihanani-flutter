import 'dart:convert';
import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_provider.dart';
import '../models/submission_model.dart';
import 'drawing_canvas.dart';
import 'status_tag.dart';

class ViewerPageItem {
  final String apiPath;
  final List<DrawStroke>? strokes;
  const ViewerPageItem({required this.apiPath, this.strokes});
}

class FullscreenViewer extends StatefulWidget {
  final List<ViewerPageItem> items;
  final int initialIndex;
  final bool editable;
  final DrawTool initialTool;
  final double strokeWidth;
  final Color initialInkColor;
  final VoidCallback? onStrokesChanged;
  final void Function(List<DrawStroke> list, String snapshot)? onPushUndo;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;
  final List<String> modelAnswerIds;

  const FullscreenViewer({
    super.key,
    required this.items,
    this.initialIndex = 0,
    this.editable = false,
    this.strokeWidth = 3,
    this.initialTool = DrawTool.hand,
    this.initialInkColor = const Color(0xFFE11D48),
    this.onStrokesChanged,
    this.onPushUndo,
    this.onUndo,
    this.onRedo,
    this.modelAnswerIds = const [],
  });

  @override
  State<FullscreenViewer> createState() => _FullscreenViewerState();
}

class _FullscreenViewerState extends State<FullscreenViewer> {
  late int _index;
  late DrawTool _tool;
  late Color _inkColor;
  int _quarterTurns = 0;
  bool _hideControls = false;
  final TransformationController _transformCtrl = TransformationController();
  double _currentScale = 1.0;
  DrawStroke? _activeStroke;
  final _viewport = GlobalKey();
  final _contacts = <int>{};
  List<DrawStroke>? _before;
  bool _reference = false;
  Future<({Uint8List bytes, double ratio})>? _page;
  late double _width;
  Offset? _doubleTap;

  Future<({Uint8List bytes, double ratio})> _readPage(String path) async {
    final bytes = await AuthImageCache.load(path);
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        return (bytes: bytes, ratio: descriptor.width / descriptor.height);
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  void _finishStroke(List<DrawStroke> strokes, {bool cancel = false}) {
    final before = _before;
    _before = null;
    _activeStroke = null;
    if (before == null || before.length == strokes.length) return;
    if (cancel) {
      strokes
        ..clear()
        ..addAll(before);
    } else {
      widget.onPushUndo?.call(
        strokes,
        jsonEncode(before.map((s) => s.toJson()).toList()),
      );
      widget.onStrokesChanged?.call();
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, math.max(0, widget.items.length - 1));
    _width = widget.strokeWidth;
    _tool = widget.editable ? widget.initialTool : DrawTool.hand;
    _inkColor = widget.initialInkColor;
    _transformCtrl.addListener(() {
      final s = _transformCtrl.value.getMaxScaleOnAxis();
      if ((s - _currentScale).abs() > 0.05) {
        _doubleTap = null;
        setState(() => _currentScale = s);
      }
    });
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  void _setScale(double target) {
    final s = target.clamp(1.0, 8.0);
    if (s <= 1.01) {
      _transformCtrl.value = Matrix4.identity();
    } else {
      final size = _viewport.currentContext?.size;
      if (size == null) return;
      final focal = _doubleTap ?? size.center(Offset.zero);
      final point = _transformCtrl.toScene(focal);
      final x = (focal.dx - point.dx * s).clamp(size.width * (1 - s), 0.0);
      final y = (focal.dy - point.dy * s).clamp(size.height * (1 - s), 0.0);
      _transformCtrl.value = Matrix4.identity()
        ..setEntry(0, 0, s)
        ..setEntry(1, 1, s)
        ..setTranslationRaw(x, y, 0);
    }
    _doubleTap = null;
    setState(() => _currentScale = s);
  }

  void _goTo(int i) {
    if (_contacts.isNotEmpty || i == _index) return;
    if (i < 0 || i >= widget.items.length) return;
    _transformCtrl.value = Matrix4.identity();
    setState(() {
      _page = null;
      _quarterTurns = 0;
      _index = i;
      _currentScale = 1.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.items[_index];
    final themeProv = context.watch<ThemeProvider>();
    final inkPresets = <Color>[
      ...AppConstants.defaultInkColors,
      if (!AppConstants.defaultInkColors.any(
        (c) => AppTheme.colorToHex(c) == themeProv.inkHex,
      ))
        themeProv.inkColor,
    ];
    final showChrome = !_hideControls;
    final compact = MediaQuery.sizeOf(context).height < 460;
    final drawing = widget.editable && _tool != DrawTool.hand;
    final bottom =
        MediaQuery.paddingOf(context).bottom +
        (widget.items.length > 1 ? 118.0 : 12.0);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Flex(
          direction: MediaQuery.orientationOf(context) == Orientation.landscape
              ? Axis.horizontal
              : Axis.vertical,
          children: [
            Expanded(
              flex: 3,
              child: Stack(
                children: [
                  // المحتوى الرئيسي
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: drawing
                          ? null
                          : () =>
                                setState(() => _hideControls = !_hideControls),
                      onDoubleTapDown: drawing
                          ? null
                          : (d) => _doubleTap = d.localPosition,
                      onDoubleTap: drawing
                          ? null
                          : () => _setScale(_currentScale > 1.2 ? 1.0 : 2.5),
                      child: Listener(
                        onPointerDown: (e) {
                          _contacts.add(e.pointer);
                          if (_contacts.length > 1 && item.strokes != null) {
                            _finishStroke(item.strokes!, cancel: true);
                          }
                        },
                        onPointerUp: (e) => _contacts.remove(e.pointer),
                        onPointerCancel: (e) => _contacts.remove(e.pointer),
                        child: InteractiveViewer(
                          key: _viewport,
                          transformationController: _transformCtrl,
                          minScale: 1.0,
                          maxScale: 8.0,
                          panEnabled:
                              _tool == DrawTool.hand || !widget.editable,
                          scaleEnabled: true,
                          child: Center(
                            child: RotatedBox(
                              quarterTurns: _quarterTurns,
                              child: _buildPageContent(item),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // الشريط العلوي
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 10,
                    left: 14,
                    right: 14,
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (showChrome)
                            _CircleBtn(
                              icon: Icons.rotate_right_rounded,
                              onTap: () => setState(
                                () => _quarterTurns = (_quarterTurns + 1) % 4,
                              ),
                            )
                          else
                            const SizedBox(width: 48),
                          if (showChrome)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color.fromRGBO(40, 40, 40, 0.85),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(color: Colors.white38),
                              ),
                              child: Text(
                                'صفحة ${_index + 1} · ${(_currentScale * 100).round()}%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            )
                          else
                            const SizedBox.shrink(),
                          _CircleBtn(
                            icon: Icons.close_rounded,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // أزرار التكبير والتصغير الجانبية
                  if (showChrome)
                    Positioned(
                      left: 14,
                      bottom: bottom + (widget.editable ? 54 : 0),
                      child: Flex(
                        direction: compact ? Axis.horizontal : Axis.vertical,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 8,
                        children: [
                          _CircleBtn(
                            icon: Icons.add_rounded,
                            onTap: () => _setScale(_currentScale * 1.5),
                          ),
                          _CircleBtn(
                            icon: Icons.fit_screen_rounded,
                            onTap: () => _setScale(1),
                          ),
                          _CircleBtn(
                            icon: Icons.remove_rounded,
                            onTap: () => _setScale(_currentScale / 1.5),
                          ),
                        ],
                      ),
                    ),

                  // شريط أدوات الرسم (في وضع التصحيح)
                  if (widget.editable && showChrome)
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: bottom,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          spacing: 6,
                          children: [
                            _ToolPill(
                              label: '✋ تحريك',
                              active: _tool == DrawTool.hand,
                              onTap: () =>
                                  setState(() => _tool = DrawTool.hand),
                            ),
                            _ToolPill(
                              label: '✏️ قلم',
                              active: _tool == DrawTool.pen,
                              onTap: () => setState(() => _tool = DrawTool.pen),
                            ),
                            _ToolPill(
                              label: '🧽 ممحاة',
                              active: _tool == DrawTool.eraser,
                              onTap: () =>
                                  setState(() => _tool = DrawTool.eraser),
                            ),
                            _ToolPill(
                              label: 'سُمك ${_width.toStringAsFixed(1)}',
                              active: false,
                              onTap: () => setState(
                                () => _width = _width >= 6 ? 1.5 : _width + 1.5,
                              ),
                            ),
                            ...inkPresets.map((col) {
                              final active =
                                  _tool == DrawTool.pen &&
                                  _inkColor.toARGB32() == col.toARGB32();
                              return GestureDetector(
                                onTap: () => setState(() {
                                  _inkColor = col;
                                  _tool = DrawTool.pen;
                                }),
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: col,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: active
                                          ? const Color(0xFFF5B301)
                                          : Colors.white54,
                                      width: active ? 3 : 2,
                                    ),
                                  ),
                                ),
                              );
                            }),
                            for (final mark in [DrawTool.check, DrawTool.cross])
                              _ToolPill(
                                label: mark == DrawTool.check
                                    ? 'صح ✓'
                                    : 'خطأ ×',
                                active: _tool == mark,
                                onTap: () => setState(() => _tool = mark),
                              ),
                            if (widget.modelAnswerIds.isNotEmpty)
                              _ToolPill(
                                label: 'النموذج',
                                active: _reference,
                                onTap: () =>
                                    setState(() => _reference = !_reference),
                              ),
                            if (widget.onRedo != null)
                              _ToolPill(
                                label: 'إعادة',
                                active: false,
                                onTap: () {
                                  widget.onRedo!();
                                  setState(() {});
                                },
                              ),
                            _ToolPill(
                              label: '↩ تراجع',
                              active: false,
                              onTap: () {
                                widget.onUndo?.call();
                                setState(() {});
                              },
                            ),
                          ],
                        ),
                      ),
                    ),

                  // شريط الصور المصغرة بالأسفل
                  if (showChrome && widget.items.length > 1)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: EdgeInsets.fromLTRB(
                          14,
                          10,
                          14,
                          10 + MediaQuery.of(context).padding.bottom,
                        ),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black87],
                          ),
                        ),
                        height: 118 + MediaQuery.of(context).padding.bottom,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: widget.items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, i) {
                            final active = i == _index;
                            return GestureDetector(
                              onTap: () => _goTo(i),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 56,
                                    height: 74,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: active
                                            ? const Color(0xFFF5B301)
                                            : Colors.transparent,
                                        width: 2,
                                      ),
                                    ),
                                    child: AuthImage(
                                      apiPath: widget.items[i].apiPath,
                                      fit: BoxFit.cover,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      color: active
                                          ? const Color(0xFFF5B301)
                                          : Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_reference)
              Expanded(
                flex: 2,
                child: SafeArea(
                  child: ColoredBox(
                    color: const Color(0xff19191d),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'الجواب النموذجي',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  setState(() => _reference = false),
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        Expanded(
                          child: PageView.builder(
                            itemCount: widget.modelAnswerIds.length,
                            itemBuilder: (context, i) => InteractiveViewer(
                              maxScale: 5,
                              child: AuthImage(
                                apiPath: 'pic?id=${widget.modelAnswerIds[i]}',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageContent(ViewerPageItem item) {
    final strokes = item.strokes;
    if (strokes == null) {
      return AuthImage(apiPath: item.apiPath, fit: BoxFit.contain);
    }

    return FutureBuilder(
      key: ValueKey(item.apiPath),
      future: _page ??= _readPage(item.apiPath),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: FilledButton(
              onPressed: () => setState(() => _page = null),
              child: const Text('إعادة تحميل الورقة'),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }
        final (:bytes, :ratio) = snap.data!;
        final canDraw = widget.editable && _tool != DrawTool.hand;

        return AspectRatio(
          aspectRatio: ratio,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              return Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: canDraw
                    ? (d) {
                        if (_contacts.isNotEmpty) return;
                        _before = List.of(strokes);
                        final nx = (d.localPosition.dx / size.width * 1000)
                            .roundToDouble();
                        final ny = (d.localPosition.dy / size.width * 1000)
                            .roundToDouble();
                        if (_tool == DrawTool.pen) {
                          _activeStroke = DrawStroke(
                            colorHex: AppTheme.colorToHex(_inkColor),
                            width: _width,
                            points: [nx, ny],
                          );
                          strokes.add(_activeStroke!);
                          setState(() {});
                        } else if (_tool == DrawTool.check ||
                            _tool == DrawTool.cross) {
                          final x = nx.clamp(34.0, 966.0);
                          final h = (30 * size.width / size.height).clamp(
                            8.0,
                            80.0,
                          );
                          final y = ny.clamp(h, 1000 - h);
                          void line(List<double> points) => strokes.add(
                            DrawStroke(
                              colorHex: _tool == DrawTool.check
                                  ? '#15803D'
                                  : '#DC2626',
                              width: math.max(5.0, _width),
                              points: points,
                            ),
                          );
                          if (_tool == DrawTool.check) {
                            line([x - 30, y, x - 9, y + h * .7, x + 30, y - h]);
                          } else {
                            line([x - 28, y - h, x + 28, y + h]);
                            line([x - 28, y + h, x + 28, y - h]);
                          }
                          setState(() {});
                        } else {
                          _eraseAt(strokes, nx, ny);
                        }
                      }
                    : null,
                onPointerMove: canDraw
                    ? (d) {
                        if (_before == null ||
                            _contacts.length != 1 ||
                            !size.contains(d.localPosition)) {
                          return;
                        }
                        final nx = (d.localPosition.dx / size.width * 1000)
                            .roundToDouble();
                        final ny = (d.localPosition.dy / size.width * 1000)
                            .roundToDouble();
                        if (_tool == DrawTool.pen && _activeStroke != null) {
                          final l = _activeStroke!.points;
                          final minStep = _currentScale > 2 ? 1 : 2;
                          if ((nx - l[l.length - 2]).abs() +
                                  (ny - l[l.length - 1]).abs() >=
                              minStep) {
                            l.addAll([nx, ny]);
                            setState(() {});
                          }
                        } else if (_tool == DrawTool.eraser) {
                          _eraseAt(strokes, nx, ny);
                        }
                      }
                    : null,
                onPointerUp: (_) => _finishStroke(strokes),
                onPointerCancel: (_) => _finishStroke(strokes, cancel: true),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      child: Image.memory(bytes, fit: BoxFit.fill),
                    ),
                    CustomPaint(painter: StrokePainter(strokes)),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _eraseAt(List<DrawStroke> strokes, double x, double y) {
    final n = strokes.length;
    for (int i = strokes.length - 1; i >= 0; i--) {
      final p = strokes[i].points;
      for (int j = 0; j < p.length; j += 2) {
        if ((p[j] - x).abs() < 16 && (p[j + 1] - y).abs() < 16) {
          strokes.removeAt(i);
          break;
        }
      }
    }
    if (strokes.length != n) {
      setState(() {});
    }
  }
}

class _CircleBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color.fromRGBO(40, 40, 40, 0.85),
      shape: const CircleBorder(side: BorderSide(color: Colors.white38)),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 46,
          height: 46,
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

class _ToolPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ToolPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFFF5B301)
              : const Color.fromRGBO(40, 40, 40, 0.88),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: active ? const Color(0xFFF5B301) : Colors.white38,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.black : Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
