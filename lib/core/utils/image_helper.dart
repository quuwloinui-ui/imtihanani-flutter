import '../l10n/app_strings.dart';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

class ImageHelper {
  /// ضغط صورة الإجابة إلى JPEG أقل من 600KB (بحد أقصى 1600px)
  static Uint8List compressAnswerJpeg(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw Exception(AppStrings.imageReadFailed);
    }
    final w = decoded.width;
    final h = decoded.height;
    double scale = math.min(1.0, 1600.0 / math.max(w, h));
    int quality = 78;
    Uint8List? out;

    for (int k = 0; k < 5; k++) {
      final nw = math.max(1, (w * scale).round());
      final nh = math.max(1, (h * scale).round());
      final resized = (nw == w && nh == h)
          ? decoded
          : img.copyResize(
              decoded,
              width: nw,
              height: nh,
              interpolation: img.Interpolation.linear,
            );
      out = Uint8List.fromList(img.encodeJpg(resized, quality: quality));
      if (out.length <= 600000) break;
      scale *= 0.8;
      quality = math.max(60, quality - 6);
    }

    if (out == null || out.length > 690000) {
      throw Exception(AppStrings.imageCompressFailed);
    }
    return out;
  }

  /// ضغط صورة الأسئلة/الأجوبة النموذجية (Base64 < 850KB)
  static String compressExamImageBase64(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw Exception(AppStrings.imageReadFailed);
    }
    final w = decoded.width;
    final h = decoded.height;
    double scale = math.min(1.0, 1500.0 / math.max(w, h));
    int quality = 72;
    String b64 = '';

    for (int k = 0; k < 4; k++) {
      final nw = math.max(1, (w * scale).round());
      final nh = math.max(1, (h * scale).round());
      final resized = (nw == w && nh == h)
          ? decoded
          : img.copyResize(
              decoded,
              width: nw,
              height: nh,
              interpolation: img.Interpolation.linear,
            );
      final jpg = img.encodeJpg(resized, quality: quality);
      b64 = base64Encode(jpg);
      if (b64.length < 850000) break;
      scale *= 0.75;
      quality = 65;
    }
    return b64;
  }

  /// ضغط صورة الدردشة (Base64 < 700KB)
  static String compressChatImageBase64(Uint8List rawBytes) =>
      _thumbnail(rawBytes, 1280, 700000, 850000);

  // The profile endpoint accepts at most 350,000 characters including the URI.
  static String compressAvatarBase64(Uint8List rawBytes) =>
      _thumbnail(rawBytes, 512, 220000, 349950);

  static String _thumbnail(
    Uint8List rawBytes,
    double maxEdge,
    int target,
    int limit,
  ) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw Exception(AppStrings.imageReadFailed);
    }
    final w = decoded.width;
    final h = decoded.height;
    double scale = math.min(1.0, maxEdge / math.max(w, h));
    int quality = 75;
    String b64 = '';

    for (int k = 0; k < 6; k++) {
      final nw = math.max(1, (w * scale).round());
      final nh = math.max(1, (h * scale).round());
      final resized = (nw == w && nh == h)
          ? decoded
          : img.copyResize(
              decoded,
              width: nw,
              height: nh,
              interpolation: img.Interpolation.linear,
            );
      final jpg = img.encodeJpg(resized, quality: quality);
      b64 = base64Encode(jpg);
      if (b64.length < target) break;
      scale *= 0.8;
      quality = math.max(60, quality - 5);
    }
    if (b64.length > limit) {
      throw Exception(AppStrings.imageCompressFailed);
    }
    return b64;
  }
}
