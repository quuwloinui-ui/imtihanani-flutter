import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class AssistantWelcomeOverlay extends StatefulWidget {
  const AssistantWelcomeOverlay({super.key, required this.colors});

  final AppThemeColors colors;

  static Future<void> show(BuildContext context, AppThemeColors colors) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'welcome',
      barrierColor: Colors.black.withValues(alpha: 0.52),
      transitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (_, __, ___) => AssistantWelcomeOverlay(colors: colors),
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(scale: curved, child: child),
        );
      },
    );
  }

  @override
  State<AssistantWelcomeOverlay> createState() =>
      _AssistantWelcomeOverlayState();
}

class _AssistantWelcomeOverlayState extends State<AssistantWelcomeOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _blinkCtrl;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _blinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _blinkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: c.primary.withValues(alpha: 0.25), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: c.primary.withValues(alpha: 0.16),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // شخصية المساعد المحلي المتحركة
              AnimatedBuilder(
                animation: Listenable.merge([_floatCtrl, _blinkCtrl]),
                builder: (_, __) {
                  final dy = -6.0 * _floatCtrl.value;
                  final blink = _blinkCtrl.value > 0.92 ? 0.15 : 1.0;
                  return Transform.translate(
                    offset: Offset(0, dy),
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            c.primary.withValues(alpha: 0.18),
                            c.primarySoft.withValues(alpha: 0.55),
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        border: Border.all(
                          color: c.primary.withValues(alpha: 0.35),
                          width: 2,
                        ),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // رأس الشخصية
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.school_rounded,
                                  size: 24, color: c.primary),
                              const SizedBox(height: 4),
                              // العيون المتحركة
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Transform.scale(
                                    scaleY: blink,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: c.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Transform.scale(
                                    scaleY: blink,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: c.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              // ابتسامة لطيفة
                              Container(
                                width: 18,
                                height: 6,
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                        color: c.primary, width: 2.2),
                                  ),
                                  borderRadius: const BorderRadius.vertical(
                                      bottom: Radius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              Text(
                'أهلاً بك في منصة امتحاناتي',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: c.text,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'دليلك للتفوق...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: c.primary,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  label: const Text(
                    'ابدأ المذاكرة الآن',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
