import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/storage/achievements_service.dart';
import '../../core/theme/theme_provider.dart';
import '../../widgets/celebration_overlay.dart';
import '../../widgets/status_tag.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final metrics = AchievementsService.loadMetrics();
    final unlocked = AchievementsService.loadUnlockedIds();
    final unlockedCount = unlocked.length;
    final total = kAchievementBadges.length;
    final progress = total > 0 ? (unlockedCount / total) : 0.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: c.heroGradient,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.emoji_events_rounded,
                        color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AchievementsService.rankTitle(unlockedCount),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'فتحت $unlockedCount من أصل $total شارة إنجاز',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: 0.25),
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...kAchievementBadges.map((b) {
          final isOpen = unlocked.contains(b.id);
          final curVal = (metrics[b.metricKey] ?? 0).clamp(0, b.target);
          final pct = (curVal / b.target).clamp(0.0, 1.0);
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: isOpen ? () => showAchievementCelebration(context, b) : null,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: isOpen
                            ? b.color.withValues(alpha: 0.14)
                            : c.bg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isOpen ? b.color : c.border,
                          width: isOpen ? 1.8 : 1,
                        ),
                      ),
                      child: Icon(
                        b.icon,
                        color: isOpen ? b.color : c.muted,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  b.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                    color: isOpen ? c.text : c.muted,
                                  ),
                                ),
                              ),
                              StatusTag(
                                isOpen ? 'مفتوحة ✓' : '$curVal / ${b.target}',
                                tone: isOpen ? TagTone.green : TagTone.neutral,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            b.description,
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                          if (!isOpen) ...[
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: pct,
                                minHeight: 5,
                                backgroundColor: c.border,
                                color: b.color,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
