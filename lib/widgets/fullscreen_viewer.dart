import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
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
  final Color initialInkColor;
  final VoidCallback? onStrokesChanged;
  final void Function(List<DrawStroke> list, String snapshot)? onPushUndo;
  final VoidCallback? onUndo;

  const FullscreenViewer({
    super.key,
    required this.items,
    this.initialIndex = 0,
    this.editable = false,
    this.initialTool = DrawTool.hand,
    this.initialInkColor = const Color(0xFFE11D48),
    this.onStrokesChanged,
    this.onPushUndo,
    this.onUndo,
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
  final Map<String, ({double ratio})> _ratios = {};

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, math.max(0, widget.items.length - 1));
    _tool = widget.editable ? DrawTool.pen : widget.initialTool;
    _inkColor = widget.initialInkColor;
    _transformCtrl.addListener(() {
      final s = _transformCtrl.value.getMaxScaleOnAxis();
      if ((s - _currentScale).abs() > 0.05) {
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
      _transformCtrl.value = Matrix4.identity()..scale(s);
    }
    setState(() => _currentScale = s);
  }

  void _goTo(int i) {
    if (i < 0 || i >= widget.items.length) return;
    _transformCtrl.value = Matrix4.identity();
    setState(() {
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
      if (!AppConstants.defaultInkColors
          .any((c) => AppTheme.colorToHex(c) == themeProv.inkHex))
        themeProv.inkColor,
    ];
    final isZoomed = _currentScale > 1.05;
    final showChrome = !_hideControls && !isZoomed;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // المحتوى الرئيسي
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _hideControls = !_hideControls),
                onDoubleTap: () => _setScale(_currentScale > 1.2 ? 1.0 : 2.5),
                child: InteractiveViewer(
                  transformationController: _transformCtrl,
                  minScale: 1.0,
                  maxScale: 8.0,
                  panEnabled: _tool == DrawTool.hand || !widget.editable,
                  scaleEnabled: _tool == DrawTool.hand || !widget.editable,
                  child: Center(
                    child: RotatedBox(
                      quarterTurns: _quarterTurns,
                      child: _buildPageContent(item),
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
                            () => _quarterTurns = (_quarterTurns + 1) % 4),
                      )
                    else
                      const SizedBox(width: 48),
                    if (showChrome)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color.fromRGBO(40, 40, 40, 0.85),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: Colors.white38),
                        ),
                        child: Text(
                          'صفحة ${_index + 1}',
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
                bottom: (widget.editable ? 190 : 138) +
                    MediaQuery.of(context).padding.bottom,
                child: Column(
                  children: [
                    _CircleBtn(
                      icon: Icons.add_rounded,
                      onTap: () => _setScale(_currentScale * 1.5),
                    ),
                    const SizedBox(height: 10),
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
                bottom: 118 + MediaQuery.of(context).padding.bottom,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _ToolPill(
                      label: '✋ تحريك',
                      active: _tool == DrawTool.hand,
                      onTap: () => setState(() => _tool = DrawTool.hand),
                    ),
                    _ToolPill(
                      label: '✏️ قلم',
                      active: _tool == DrawTool.pen,
                      onTap: () => setState(() => _tool = DrawTool.pen),
                    ),
                    _ToolPill(
                      label: '🧽 ممحاة',
                      active: _tool == DrawTool.eraser,
                      onTap: () => setState(() => _tool = DrawTool.eraser),
                    ),
                    ...inkPresets.map((col) {
                      final active = _tool == DrawTool.pen &&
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
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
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
    );
  }

  Widget _buildPageContent(ViewerPageItem item) {
    final strokes = item.strokes;
    if (strokes == null) {
      return AuthImage(apiPath: item.apiPath, fit: BoxFit.contain);
    }

    return FutureBuilder(
      future: AuthImageCache.load(item.apiPath),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(
              child: CircularProgressIndicator(color: Colors.white));
        }
        final bytes = snap.data!;
        if (!_ratios.containsKey(item.apiPath)) {
          ui.decodeImageFromList(bytes, (img) {
            if (mounted) {
              setState(() =>
                  _ratios[item.apiPath] = (ratio: img.width / img.height));
            }
          });
        }
        final ratio = _ratios[item.apiPath]?.ratio ?? 0.75;
        final canDraw = widget.editable && _tool != DrawTool.hand;

        return AspectRatio(
          aspectRatio: ratio,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              return GestureDetector(
                onPanStart: canDraw
                    ? (d) {
                        widget.onPushUndo?.call(
                          strokes,
                          jsonEncode(strokes.map((e) => e.toJson()).toList()),
                        );
                        final nx = (d.localPosition.dx / size.width * 1000)
                            .roundToDouble();
                        final ny = (d.localPosition.dy / size.width * 1000)
                            .roundToDouble();
                        if (_tool == DrawTool.pen) {
                          _activeStroke = DrawStroke(
                            colorHex: AppTheme.colorToHex(_inkColor),
                            width: math.max(
                                1.2, 3.0 / math.max(1, _currentScale * 0.7)),
                            points: [nx, ny],
                          );
                          strokes.add(_activeStroke!);
                          setState(() {});
                          widget.onStrokesChanged?.call();
                        } else {
                          _eraseAt(strokes, nx, ny);
                        }
                      }
                    : null,
                onPanUpdate: canDraw
                    ? (d) {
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
                            widget.onStrokesChanged?.call();
                          }
                        } else if (_tool == DrawTool.eraser) {
                          _eraseAt(strokes, nx, ny);
                        }
                      }
                    : null,
                onPanEnd: canDraw ? (_) => _activeStroke = null : null,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(bytes, fit: BoxFit.fill),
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
      widget.onStrokesChanged?.call();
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

  const _ToolPill(
      {required this.label, required this.active, required this.onTap});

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
