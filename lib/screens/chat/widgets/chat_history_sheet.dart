import 'package:flutter/material.dart';
import '../../../core/utils/formatters.dart';

class ChatHistorySheet extends StatelessWidget {
  const ChatHistorySheet({super.key, required this.history});

  final List<Map<String, dynamic>> history;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('🕘 سجل التعديلات',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (int i = 0; i < history.length; i++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${i == 0 ? "النص الأصلي" : (i == history.length - 1 ? "النص الحالي" : "نسخة $i")} · ${Formatters.formatDateTime((history[i]['at'] as num?)?.toInt() ?? 0)}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 4),
                    Text((history[i]['t'] ?? '(بدون نص)').toString()),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
