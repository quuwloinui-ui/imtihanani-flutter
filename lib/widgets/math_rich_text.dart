import 'package:material_ui/material_ui.dart';
import 'package:flutter_math_fork/flutter_math.dart';

/// يعرض النصوص العربية والإنكليزية مع ترجمة معادلات LaTeX المضمنة بين $...$ أو $$...$$
class MathRichText extends StatelessWidget {
  const MathRichText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
  });

  final String text;
  final TextStyle? style;
  final TextAlign textAlign;

  static final RegExp _mathRegex = RegExp(r'\$\$(.+?)\$\$|\$(.+?)\$', dotAll: true);

  @override
  Widget build(BuildContext context) {
    if (!text.contains(r'$')) {
      return Text(text, style: style, textAlign: textAlign);
    }

    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    final matches = _mathRegex.allMatches(text).toList();
    if (matches.isEmpty) {
      return Text(text, style: baseStyle, textAlign: textAlign);
    }

    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final m in matches) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, m.start)));
      }
      final tex = (m.group(1) ?? m.group(2) ?? '').trim();
      if (tex.isNotEmpty) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Math.tex(
                tex,
                textStyle: baseStyle.copyWith(
                  fontSize: (baseStyle.fontSize ?? 15) * 1.05,
                ),
                onErrorFallback: (_) => Text(
                  tex,
                  style: baseStyle,
                ),
              ),
            ),
          ),
        );
      }
      cursor = m.end;
    }

    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
      textAlign: textAlign,
    );
  }
}
