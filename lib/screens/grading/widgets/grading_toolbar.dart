import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/drawing_canvas.dart';

class GradingToolbar extends StatelessWidget {
  const GradingToolbar({
    super.key,
    required this.canEdit,
    required this.tool,
    required this.inkColor,
    required this.inkHex,
    required this.colors,
    required this.strokeWidth,
    required this.zoom,
    required this.hasUndo,
    required this.onToolChanged,
    required this.onColorChanged,
    required this.onStrokeWidthChanged,
    required this.onZoomChanged,
    required this.onUndo,
  });

  final bool canEdit;
  final DrawTool tool;
  final Color inkColor;
  final String inkHex;
  final AppThemeColors colors;
  final double strokeWidth;
  final double zoom;
  final bool hasUndo;
  final ValueChanged<DrawTool> onToolChanged;
  final ValueChanged<Color> onColorChanged;
  final ValueChanged<double> onStrokeWidthChanged;
  final ValueChanged<double> onZoomChanged;
  final VoidCallback onUndo;

  Widget _toolButton(String label, bool active, VoidCallback onPressed) {
    final style = active
        ? ElevatedButton.styleFrom(
            minimumSize: const Size(0, 34),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          )
        : OutlinedButton.styleFrom(
            minimumSize: const Size(0, 34),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          );
    final child = Text(label, style: const TextStyle(fontSize: 12.5));
    return active
        ? ElevatedButton(onPressed: onPressed, style: style, child: child)
        : OutlinedButton(onPressed: onPressed, style: style, child: child);
  }

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (canEdit) ...[
                _toolButton('✋ تمرير', tool == DrawTool.hand,
                    () => onToolChanged(DrawTool.hand)),
                _toolButton('✏️ قلم', tool == DrawTool.pen,
                    () => onToolChanged(DrawTool.pen)),
                _toolButton('🧽 ممحاة', tool == DrawTool.eraser,
                    () => onToolChanged(DrawTool.eraser)),
                ...<Color>[
                  ...AppConstants.defaultInkColors,
                  if (!AppConstants.defaultInkColors
                      .any((color) => AppTheme.colorToHex(color) == inkHex))
                    inkColor,
                ].map((color) => GestureDetector(
                      onTap: () => onColorChanged(color),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.colorToHex(inkColor) ==
                                    AppTheme.colorToHex(color)
                                ? colors.text
                                : colors.border,
                            width: 2.5,
                          ),
                        ),
                      ),
                    )),
                for (final width in [
                  (2.0, 'رفيع'),
                  (3.5, 'متوسط'),
                  (6.0, 'سميك')
                ])
                  _toolButton(
                    width.$2,
                    (strokeWidth - width.$1).abs() < 0.2,
                    () => onStrokeWidthChanged(width.$1),
                  ),
                OutlinedButton(
                  onPressed: hasUndo ? onUndo : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child:
                      const Text('↩ تراجع', style: TextStyle(fontSize: 12.5)),
                ),
              ],
              OutlinedButton(
                onPressed: () => onZoomChanged(zoom * 0.8),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(34, 34),
                  padding: EdgeInsets.zero,
                ),
                child: const Text('－'),
              ),
              TextButton(
                  onPressed: () => onZoomChanged(1),
                  child: Text('${(zoom * 100).round()}%',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13))),
              OutlinedButton(
                onPressed: () => onZoomChanged(zoom * 1.25),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(34, 34),
                  padding: EdgeInsets.zero,
                ),
                child: const Text('＋'),
              ),
            ],
          ),
        ),
      );
}
