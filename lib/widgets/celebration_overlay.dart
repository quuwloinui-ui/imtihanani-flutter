import 'package:confetti/confetti.dart';
import 'package:material_ui/material_ui.dart';

import '../core/storage/achievements_service.dart';

Future<void> showAchievementCelebration(
  BuildContext context,
  AchievementBadge badge,
) async {
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => _CelebrationDialog(badge: badge),
  );
}

class _CelebrationDialog extends StatefulWidget {
  const _CelebrationDialog({required this.badge});
  final AchievementBadge badge;

  @override
  State<_CelebrationDialog> createState() => _CelebrationDialogState();
}

class _CelebrationDialogState extends State<_CelebrationDialog> {
  late final ConfettiController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 3))
      ..play();
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.badge;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: b.color.withValues(alpha: 0.14),
                    border: Border.all(color: b.color, width: 2.5),
                  ),
                  child: Icon(b.icon, color: b.color, size: 40),
                ),
                const SizedBox(height: 14),
                const Text(
                  '🎉 إنجاز جديد مفتوح!',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  b.title,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: b.color,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  b.description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('استمر يا بطل 🚀'),
              ),
            ],
          ),
          ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            shouldLoop: false,
            numberOfParticles: 40,
          ),
        ],
      ),
    );
  }
}
