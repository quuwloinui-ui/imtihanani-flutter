import 'package:imtihanani/core/utils/app_log.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../widgets/status_tag.dart';
import '../constants/app_constants.dart';

const adminPhone = '9647723484074';

Uri contactUri({
  bool whatsapp = false,
  String? text,
  String? startParam,
  String username = AppConstants.adminTelegramHandle,
}) {
  final params = {
    if (whatsapp)
      'phone': adminPhone
    else
      'domain': username.replaceFirst('@', '').trim(),
    if (!whatsapp && startParam != null && startParam.isNotEmpty)
      'start': startParam,
    if (text != null && text.isNotEmpty) 'text': text,
  };
  return Uri(
    scheme: whatsapp ? 'whatsapp' : 'tg',
    host: whatsapp ? 'send' : 'resolve',
    query: params.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&'),
  );
}

Future<void> openTelegramDirect(
  BuildContext context, {
  String username = AppConstants.adminTelegramHandle,
  String? startParam,
  String? text,
}) => _open(
  context,
  contactUri(username: username, startParam: startParam, text: text),
  '@${username.replaceFirst('@', '')}',
  text,
);

Future<void> openWhatsAppDirect(BuildContext context, {String? text}) => _open(
  context,
  contactUri(whatsapp: true, text: text),
  '+$adminPhone',
  text,
);

Future<void> _open(
  BuildContext context,
  Uri uri,
  String contact,
  String? draft,
) async {
  try {
    if (await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_self',
    )) {
      return;
    }
  } catch (e, st) {
    AppLog.error('contact.open', e, st);
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('تعذّر فتح التطبيق مباشرة'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('تأكد من تثبيت التطبيق، أو انسخ بيانات التواصل.'),
            SelectableText(contact, textDirection: TextDirection.ltr),
            if (draft != null) SelectableText(draft),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: contact));
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted) showAppToast(context, 'تم النسخ');
          },
          child: const Text('نسخ'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إغلاق'),
        ),
      ],
    ),
  );
}
