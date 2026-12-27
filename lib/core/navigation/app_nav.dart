import 'package:material_ui/material_ui.dart';

/// نقطة واحدة للتنقل بين الشاشات: أي تغيير في الانتقالات أو التسجيل
/// (analytics / أسماء المسارات) يتم هنا فقط بدل تكراره في كل شاشة.
class AppNav {
  AppNav._();

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// يفتح شاشة جديدة ويعيد القيمة الممررة عند الإغلاق (إن وُجدت).
  static Future<dynamic> push(
    BuildContext context,
    Widget page, {
    bool fullscreenDialog = false,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        settings: RouteSettings(name: page.runtimeType.toString()),
        fullscreenDialog: fullscreenDialog,
        builder: (_) => page,
      ),
    );
  }
}
