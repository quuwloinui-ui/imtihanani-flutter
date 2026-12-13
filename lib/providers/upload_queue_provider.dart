import '../core/l10n/app_strings.dart';
import '../repositories/grading_repository.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../core/network/api_client.dart';
import '../core/storage/prefs_storage.dart';
import '../core/utils/image_helper.dart';
import '../core/utils/app_log.dart';
import '../core/utils/io_helper.dart';

enum UploadStatus { wait, uploading, ok, error }

class UploadQueueItem {
  final String key;
  final String examId;
  final String sig;
  final String filePath;
  Uint8List? compressedBytes;
  UploadStatus status;
  String errorMsg;

  UploadQueueItem({
    required this.key,
    required this.examId,
    required this.sig,
    required this.filePath,
    this.compressedBytes,
    this.status = UploadStatus.wait,
    this.errorMsg = '',
  });

  Map<String, dynamic> toPersistJson() => {
        'k': key,
        'e': examId,
        's': sig,
        'p': filePath,
        'st': status == UploadStatus.error ? 'er' : 'wait',
        'm': errorMsg,
      };
}

class UploadQueueProvider extends ChangeNotifier {
  static const _persistKey = 'upq_v1';
  final List<UploadQueueItem> _items = [];
  final Set<String> _sigs = {};
  int _running = 0;
  bool _replacing = false;
  bool _restored = false;
  VoidCallback? onBatchCompleted;

  List<UploadQueueItem> itemsForExam(String examId) =>
      _items.where((x) => x.examId == examId).toList();

  bool get isBusy => _items.any((x) =>
      x.status == UploadStatus.wait || x.status == UploadStatus.uploading);

  bool hasFailedForExam(String examId) =>
      _items.any((x) => x.examId == examId && x.status == UploadStatus.error);

  /// استعادة الطابور غير المكتمل عند إعادة فتح التطبيق
  Future<void> restoreQueue() async {
    if (_restored) return;
    _restored = true;
    if (kIsWeb) return;
    try {
      final raw = PrefsStorage.getString(_persistKey);
      if (raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is! List) return;
      for (final row in list.whereType<Map>()) {
        final path = (row['p'] ?? '').toString();
        final sig = (row['s'] ?? '').toString();
        if (sig.isEmpty || _sigs.contains(sig)) continue;
        final exists = path.isNotEmpty && localFileExistsSync(path);
        final missing = !exists;
        final durablePath = exists ? path : '';
        _sigs.add(sig);
        _items.add(UploadQueueItem(
          key: (row['k'] ?? _genKey()).toString(),
          examId: (row['e'] ?? '').toString(),
          sig: sig,
          filePath: durablePath,
          status: missing || row['st'] == 'er' ? UploadStatus.error : UploadStatus.wait,
          errorMsg: missing ? 'ملف الإجابة المحلي مفقود؛ أعد اختيار الصفحة لإعادة رفعها' : (row['m'] ?? '').toString(),
        ));
      }
      if (_items.isNotEmpty) {
        _notify();
        _pump();
        _pump();
      }
    } catch (e, st) {
      AppLog.error('upload_queue_provider', e, st);
    }
  }

  Future<void> _persist() async {
    if (kIsWeb) return;
    final pending = _items
        .where((x) => x.status != UploadStatus.ok)
        .map((x) => x.toPersistJson())
        .toList();
    await PrefsStorage.setString(
        _persistKey, pending.isEmpty ? '' : jsonEncode(pending));
  }

  String _genKey() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final rng = Random.secure();
    return List.generate(12, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  Future<int> enqueueFiles(String examId, List<XFile> files) async {
    int duplicates = 0;
    for (final f in files) {
      final len = await f.length();
      final sig = '$examId|${f.name}|$len';
      if (_sigs.contains(sig)) {
        duplicates++;
        continue;
      }
      _sigs.add(sig);
      final itemKey = _genKey();
      final durablePath = kIsWeb
          ? f.path
          : await copyToPersistentStorage(f.path, itemKey);
      _items.add(UploadQueueItem(
        key: itemKey,
        examId: examId,
        sig: sig,
        filePath: durablePath,
      ));
    }
    await _persist();
    _notify();
    _pump();
    _pump();
    return duplicates;
  }

  void retryItem(String key) {
    final idx = _items.indexWhere((x) => x.key == key);
    if (idx < 0) return;
    _items[idx].status = UploadStatus.wait;
    _items[idx].errorMsg = '';
    _persist();
    _notify();
    _pump();
  }

  void retryAllFailedOnOnline() {
    bool changed = false;
    for (final x in _items) {
      if (x.status == UploadStatus.error) {
        x.status = UploadStatus.wait;
        x.errorMsg = '';
        changed = true;
      }
    }
    if (changed) {
      _persist();
      _notify();
      _pump();
      _pump();
    }
  }

  Future<void> _pump() async {
    if (_running >= 2) return;
    final idx = _items.indexWhere((x) => x.status == UploadStatus.wait);
    if (idx < 0) return;
    final item = _items[idx];
    _running++;
    item.status = UploadStatus.uploading;
    _notify();

    try {
      if (item.compressedBytes == null) {
        final raw = await XFile(item.filePath).readAsBytes();
        item.compressedBytes =
            await compute(ImageHelper.compressAnswerJpeg, raw);
        _notify();
      }
      await _sendWithRetry(item);
      item.status = UploadStatus.ok;
      await _persist();
      _notify();
      late final Timer timer;
      timer = Timer(const Duration(seconds: 6), () {
        _cleanupTimers.remove(timer);
        if (_disposed) return;
        _items.remove(item);
        _sigs.remove(item.sig);
        _notify();
      });
      _cleanupTimers.add(timer);
    } on ApiException catch (e) {
      item.status = UploadStatus.error;
      item.errorMsg = e.message;
      await _persist();
      _notify();
    } catch (e) {
      item.status = UploadStatus.error;
      item.errorMsg = e.toString();
      await _persist();
      _notify();
    }

    _running--;
    _notify();
    if (!isBusy) {
      onBatchCompleted?.call();
    }
    _pump();
  }

  Future<void> _sendWithRetry(UploadQueueItem item) async {
    ApiException? last;
    final rng = Random();
    for (int t = 0; t < 4; t++) {
      try {
        await GradingRepository.instance
            .uploadPage(item.examId, item.key, item.compressedBytes!);
        return;
      } on ApiException catch (e) {
        if (e.statusCode == 401) rethrow;
        if (e.statusCode != null &&
            e.statusCode! < 500 &&
            e.statusCode != 429) {
          rethrow;
        }
        last = e;
      } catch (e) {
        last = ApiException(e.toString());
      }
      if (t < 3) {
        await Future.delayed(
            Duration(milliseconds: 1500 * (t + 1) + rng.nextInt(800)));
      }
    }
    throw last ?? ApiException('تعذّر الرفع');
  }

  Future<void> replacePage(String examId, int pageIndex, XFile file) async {
    if (_replacing) throw ApiException('انتظر انتهاء الاستبدال الحالي');
    if (isBusy) throw ApiException(AppStrings.waitForUploads);
    _replacing = true;
    try {
      final raw = await file.readAsBytes();
      final bytes = await compute(ImageHelper.compressAnswerJpeg, raw);
      final k = _genKey();
      ApiException? last;
      for (int t = 0; t < 3; t++) {
        try {
          await GradingRepository.instance
              .replacePage(examId, pageIndex, k, bytes);
          last = null;
          break;
        } on ApiException catch (e) {
          if (e.statusCode == 401 ||
              (e.statusCode != null &&
                  e.statusCode! < 500 &&
                  e.statusCode != 429)) {
            rethrow;
          }
          last = e;
        } catch (e) {
          last = ApiException(e.toString());
        }
        if (t < 2) await Future.delayed(Duration(milliseconds: 1200 * (t + 1)));
      }
      if (last != null) throw last;
    } finally {
      _replacing = false;
    }
  }

  bool _disposed = false;
  final Set<Timer> _cleanupTimers = {};

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final t in _cleanupTimers) {
      t.cancel();
    }
    _cleanupTimers.clear();
    super.dispose();
  }

  void clear() {
    for (final t in _cleanupTimers) {
      t.cancel();
    }
    _cleanupTimers.clear();
    _items.clear();
    _sigs.clear();
    _running = 0;
    _persist();
    _notify();
  }
}
