import 'package:dio/dio.dart';

bool localFileExistsSync(String path) => false;

Future<String> copyToPersistentStorage(String sourcePath, String key) async =>
    sourcePath;

Future<void> discardUpload(String key) async {}

Future<void> configurePersistentCookies(Dio dio) async {
  // على الويب يدير المتصفح ملفات الارتباط تلقائياً
  dio.options.extra['withCredentials'] = true;
}

Future<void> clearPersistentCookies() async {}
