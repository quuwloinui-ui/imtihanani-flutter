import 'dart:typed_data';
import 'base_repository.dart';

/// تحميل الصور والملفات الثنائية المحمية بالجلسة
class MediaRepository extends BaseRepository {
  MediaRepository([super.gateway]);
  static final MediaRepository instance = MediaRepository();

  Future<Uint8List> load(String path) => api.getBytes(path);
}
