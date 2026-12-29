import 'package:material_ui/material_ui.dart';

import '../../../models/user_model.dart';
import '../../../services/notification_service.dart';

class NotificationOptions extends StatefulWidget {
  const NotificationOptions({super.key, required this.user});
  final UserModel user;
  @override
  State<NotificationOptions> createState() => _NotificationOptionsState();
}

class _NotificationOptionsState extends State<NotificationOptions> {
  final pending = <String, bool>{};
  Future<void> toggle(String type, bool value) async {
    setState(() => pending[type] = value);
    try {
      await NotificationService.instance.setCategory(
        widget.user.code,
        widget.user.gids,
        type,
        value,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('تعذّرت مزامنة الإشعارات'),
            action: SnackBarAction(
              label: 'إعادة المحاولة',
              onPressed: () {
                if (mounted) toggle(type, value);
              },
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => pending.remove(type));
    }
  }

  @override
  Widget build(BuildContext context) => ExpansionTile(
    leading: Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Theme.of(context).colorScheme.secondary.withValues(
          alpha: Theme.of(context).brightness == Brightness.dark ? .22 : .12,
        ),
      ),
      child: Icon(
        Icons.notifications_outlined,
        size: 21,
        color: Theme.of(context).colorScheme.secondary,
      ),
    ),
    title: const Text('الإشعارات'),
    subtitle: const Text('اختر تنبيهات المسابقات على هذا الجهاز'),
    children: [
      for (final e in NotificationService.categories.entries)
        SwitchListTile.adaptive(
          title: Text(e.value),
          value:
              pending[e.key] ??
              NotificationService.enabled(widget.user.code, e.key),
          onChanged: pending.containsKey(e.key)
              ? null
              : (v) => toggle(e.key, v),
        ),
    ],
  );
}
