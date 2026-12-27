import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/theme/theme_provider.dart';

/// حاوية متجاوبة تضمن عرضاً مثالياً على الهواتف والأجهزة اللوحية وسطح المكتب
class ResponsiveContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = 720,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// بطاقة تحميل متدرجة (Skeleton Shimmer) بديلة عن مؤشر التحميل التقليدي
class SkeletonCard extends StatefulWidget {
  final int lines;
  const SkeletonCard({super.key, this.lines = 3});

  @override
  State<SkeletonCard> createState() => _SkeletonCardState();
}

class _SkeletonCardState extends State<SkeletonCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final col = Color.lerp(c.border, c.bg, _ctrl.value)!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(widget.lines, (i) {
                final factor = i == 0 ? 0.55 : (i == 1 ? 0.92 : 0.7);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: FractionallySizedBox(
                    widthFactor: factor,
                    child: Container(
                      height: i == 0 ? 18 : 13,
                      decoration: BoxDecoration(
                        color: col,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  final int count;
  const SkeletonList({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: count,
      itemBuilder: (_, __) => const SkeletonCard(),
    );
  }
}
