import 'package:imtihanani/core/utils/app_log.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../widgets/status_tag.dart';
import '../constants/app_constants.dart';

/// يفتح تطبيق تيليجرام مباشرة عبر بروتوكول tg:// دون المرور بمتصفح.
/// وإذا تعذّر الفتح، يعرض رسالة مراسلة المعرف @Mostfai0.
Future<void> openTelegramDirect(
  BuildContext context, {
  String username = AppConstants.adminTelegramHandle,
  String? startParam,
  String? text,
}) async {
  final cleanUser = username.replaceFirst('@', '').trim();
  final query = <String, String>{
    'domain': cleanUser,
    if (startParam != null && startParam.isNotEmpty) 'start': startParam,
    if (text != null && text.isNotEmpty) 'text': text,
  };
  final tgUri = Uri(
    scheme: 'tg',
    host: 'resolve',
    query: query.entries
        .map(
          (e) =>
              '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
        )
        .join('&'),
  );

  final webUri = Uri.https('t.me', '/$cleanUser', {
    if (text != null) 'text': text,
    if (startParam != null) 'start': startParam,
  });
  try {
    final launched = await launchUrl(
      kIsWeb ? webUri : tgUri,
      mode: LaunchMode.externalApplication,
    );
    if (launched) return;
  } catch (error, stack) {
    AppLog.error('telegram_launcher', error, stack);
  }

  if (!kIsWeb) {
    try {
      if (await launchUrl(webUri, mode: LaunchMode.externalApplication)) return;
    } catch (error, stack) {
      AppLog.error('telegram_launcher', error, stack);
    }
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('تعذّر فتح تيليجرام مباشرة'),
      content: SelectableText(
        'يرجى مراسلة المعرف أدناه:\n@${AppConstants.adminTelegramHandle}\n${text ?? ''}',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(
              const ClipboardData(text: '@${AppConstants.adminTelegramHandle}'),
            );
            Navigator.pop(ctx);
            if (!context.mounted) return;
            showAppToast(
              context,
              'تم نسخ المعرف @${AppConstants.adminTelegramHandle}',
            );
          },
          child: const Text('نسخ المعرف'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('حسناً'),
        ),
      ],
    ),
  );
}
