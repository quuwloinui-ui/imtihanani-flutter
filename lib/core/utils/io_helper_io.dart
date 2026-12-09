import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';

PersistCookieJar? _cookieJar;

bool localFileExistsSync(String path) => File(path).existsSync();

Future<void> configurePersistentCookies(Dio dio) async {
  final dir = await getApplicationDocumentsDirectory();
  final cookieDir = Directory('${dir.path}/cookies');
  if (!cookieDir.existsSync()) {
    cookieDir.createSync(recursive: true);
  }
  _cookieJar = PersistCookieJar(storage: FileStorage(cookieDir.path));
  dio.interceptors.add(CookieManager(_cookieJar!));
}

Future<void> clearPersistentCookies() async {
  await _cookieJar?.deleteAll();
}
