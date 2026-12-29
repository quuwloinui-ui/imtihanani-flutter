import 'package:material_ui/material_ui.dart';

import '../core/utils/telegram_launcher.dart';
import '../core/constants/app_constants.dart';

class AdminContacts extends StatelessWidget {
  const AdminContacts({super.key});
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    children: [
      TextButton.icon(
        onPressed: () => openTelegramDirect(context),
        icon: const Icon(Icons.send_rounded, size: 18),
        label: const Text('تيليجرام ‎@${AppConstants.adminTelegramHandle}'),
      ),
      TextButton.icon(
        onPressed: () => openWhatsAppDirect(context),
        icon: const Icon(Icons.chat_outlined, size: 18),
        label: const Text('واتساب'),
      ),
    ],
  );
}
