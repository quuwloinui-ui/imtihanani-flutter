import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';

PersistCookieJar? _cookieJar;

bool localFileExistsSync(String path) => File(path).existsSync();

Future<String> copyToPersistentStorage(String sourcePath, String key) async {
  final dir = await getApplicationDocumentsDirectory();
  final queueDir = Directory('${dir.path}/upload_queue');
  await queueDir.create(recursive: true);
  final safeKey = key.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
  final target = File('${queueDir.path}/$safeKey.jpg');
  await File(sourcePath).copy(target.path);
  return target.path;
}

Future<void> discardUpload(String key) async {
  if (!RegExp(r'^[a-z0-9]{12}$').hasMatch(key)) return;
  final dir = await getApplicationDocumentsDirectory();
  final file = File('${dir.path}/upload_queue/$key.jpg');
  if (await file.exists()) await file.delete();
}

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
