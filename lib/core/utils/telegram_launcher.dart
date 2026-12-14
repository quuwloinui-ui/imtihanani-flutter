import 'package:flutter/material.dart';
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
  final tgUri = Uri(scheme: 'tg', host: 'resolve', queryParameters: query);

  try {
    final launched = await launchUrl(
      tgUri,
      mode: LaunchMode.externalApplication,
    );
    if (launched) return;
  } catch (_) {
    // في حال عدم توفر تطبيق تيليجرام، نعرض رسالة المعرف أدناه.
  }

  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('تعذّر فتح تيليجرام مباشرة'),
      content: const SelectableText(
        'يرجى مراسلة المعرف أدناه:\n@${AppConstants.adminTelegramHandle}',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
