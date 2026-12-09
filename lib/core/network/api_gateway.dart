import 'dart:typed_data';

/// واجهة الشبكة التي تعتمد عليها المستودعات. تتيح استبدال الشبكة الحقيقية
/// بنسخة وهمية في الاختبارات بدون أي اتصال فعلي.
abstract class ApiGateway {
  Future<Map<String, dynamic>> get(String path);
  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]);
  Future<Map<String, dynamic>> postBytes(
    String path,
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  });
  Future<Uint8List> getBytes(String path);
}
