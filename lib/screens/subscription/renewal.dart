import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_config.dart';
import '../../models/group_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/group_repository.dart';
import '../../widgets/status_tag.dart';
import '../admin/user_detail_screen.dart';

String renewalMessage(String ref) {
  final link = Uri.parse(AppConfig.baseUrl)
      .replace(path: '/', queryParameters: {'renew': ref});
  return 'مرحباً، أود تجديد اشتراكي في امتحاناتي.\nرابط حسابي للإدارة\n$link';
}

Future<void> openRenewal(BuildContext context, String ref) async {
  final admin = context.read<AuthProvider>().user;
  try {
    final result = await AuthRepository.instance.resolveRenewal(ref);
    final user =
        UserModel.fromJson(Map<String, dynamic>.from(result['user'] as Map));
    final data = await GroupRepository.instance.groups();
    final groups = (data['groups'] as List? ?? [])
        .whereType<Map>()
        .map((m) => GroupModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    if (!context.mounted ||
        context.read<AuthProvider>().user?.code != admin?.code) {
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => UserDetailScreen(user: user, groups: groups)));
  } catch (_) {
    if (context.mounted) {
      showAppToast(
          context, 'تعذّر فتح حساب التجديد. تحقّق من الرابط وصلاحيات الإدارة',
          isError: true);
    }
  }
}
