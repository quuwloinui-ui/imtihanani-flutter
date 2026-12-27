import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import 'account_controller.dart';
import 'widgets/account_view.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) {
        final controller = AccountController(context.read<AuthProvider>());
        if (controller.isStudent) {
          controller.loadStudentAccount(context: context);
        }
        return controller;
      },
      child: Consumer<AccountController>(
        builder: (_, controller, __) => AccountView(controller: controller),
      ),
    );
  }
}
