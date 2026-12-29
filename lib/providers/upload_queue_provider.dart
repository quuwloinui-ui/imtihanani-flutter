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
  bool retryOnReconnect;

  UploadQueueItem({
    required this.key,
    required this.examId,
    required this.sig,
    required this.filePath,
    this.compressedBytes,
    this.status = UploadStatus.wait,
    this.errorMsg = '',
    this.retryOnReconnect = false,
  });

  Map<String, dynamic> toPersistJson() => {
    'k': key,
    'e': examId,
    's': sig,
    'p': filePath,
    'st': status == UploadStatus.error ? 'er' : 'wait',
    'm': errorMsg,
    'retry': retryOnReconnect,
  };
}

class UploadQueueProvider extends ChangeNotifier {
  String? _owner;
  int _generation = 0;
  bool _online = true;
  Future<void> _insertion = Future.value();
  Future<void> _compression = Future.value();
  Future<void> _writes = Future.value();
  String get _persistKey => 'upq_v2_$_owner';

  void bindAccount(String? code) {
    if (_disposed || code == _owner) return;
    if (_owner != null) clear();
    _owner = code;
    _restored = false;
    if (code != null && code.isNotEmpty) unawaited(restoreQueue());
  }

  bool get online => _online;
  void setOnline(bool online) {
    if (_online == online || _disposed) return;
    _online = online;
    _notify();
    if (online) {
      retryAllFailedOnOnline();
      unawaited(_pump());
      unawaited(_pump());
    }
  }

  final List<UploadQueueItem> _items = [];
  final Set<String> _sigs = {};
  int _running = 0;
  bool _replacing = false;
  bool _restored = false;
  VoidCallback? onBatchCompleted;

  List<UploadQueueItem> itemsForExam(String examId) =>
      _items.where((x) => x.examId == examId).toList();

  int _preparing = 0;
  bool get isBusy =>
      _preparing > 0 ||
      _replacing ||
      _items.any(
        (x) =>
            x.status == UploadStatus.wait || x.status == UploadStatus.uploading,
      );

  bool hasFailedForExam(String examId) =>
      _items.any((x) => x.examId == examId && x.status == UploadStatus.error);

  /// استعادة الطابور غير المكتمل عند إعادة فتح التطبيق
  Future<void> restoreQueue() async {
    if (_restored || _owner == null || _disposed) return;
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
        final resume = !missing && _online && row['retry'] == true;
        final durablePath = exists ? path : '';
        _sigs.add(sig);
        _items.add(
          UploadQueueItem(
            key: (row['k'] ?? _genKey()).toString(),
            examId: (row['e'] ?? '').toString(),
            sig: sig,
            filePath: durablePath,
            retryOnReconnect: !missing && !resume && row['retry'] == true,
            status: missing || (row['st'] == 'er' && !resume)
                ? UploadStatus.error
                : UploadStatus.wait,
            errorMsg: missing
                ? 'ملف الإجابة المحلي مفقود؛ أعد اختيار الصفحة لإعادة رفعها'
                : resume
                ? ''
                : (row['m'] ?? '').toString(),
          ),
        );
      }
      if (_items.isNotEmpty) {
        _notify();
        unawaited(_pump());
        unawaited(_pump());
      }
    } catch (e, st) {
      AppLog.error('upload_queue_provider', e, st);
    }
  }

  Future<bool> _persist() async {
    if (kIsWeb) return true;
    final pending = _items
        .where((x) => x.status != UploadStatus.ok)
        .map((x) => x.toPersistJson())
        .toList();
    if (_owner == null) return false;
    final key = _persistKey;
    final value = pending.isEmpty ? '' : jsonEncode(pending);
    var saved = false;
    _writes = _writes
        .then((_) async {
          saved = await PrefsStorage.saveString(key, value);
        })
        .catchError((Object e, StackTrace st) {
          AppLog.error('queue.save', e, st);
        });
    await _writes;
    return saved;
  }

  void _discard(String key) {
    if (!kIsWeb) {
      unawaited(
        discardUpload(key).catchError((Object e, StackTrace st) {
          AppLog.error('queue.cleanup', e, st);
        }),
      );
    }
  }

  String _genKey() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final rng = Random.secure();
    return List.generate(12, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  Future<int> enqueueFiles(String examId, List<XFile> files) async {
    final generation = _generation;
    if (_owner == null || _disposed) throw ApiException('سجّل الدخول أولاً');
    final previous = _insertion;
    final inserted = Completer<void>();
    _insertion = inserted.future;
    _preparing++;
    _notify();
    int duplicates = 0;
    var saveFailed = false;
    try {
      await previous;
      if (_disposed || generation != _generation) return duplicates;
      for (final f in files) {
        final len = await f.length();
        if (_disposed || generation != _generation) return duplicates;
        final base = '$examId|${f.name}|$len';
        // Phone cameras often reuse a name. Only compare bytes on a collision.
        final matches = _items
            .where((i) => i.sig == base || i.sig.startsWith('$base|'))
            .toList();
        Uint8List? incoming;
        var duplicate = false;
        for (final other in matches) {
          if (other.filePath.isEmpty || other.status == UploadStatus.ok) {
            continue;
          }
          incoming ??= await f.readAsBytes();
          try {
            final saved = await XFile(other.filePath).readAsBytes();
            if (listEquals(saved, incoming) && _items.contains(other)) {
              duplicate = true;
              break;
            }
          } catch (e, st) {
            AppLog.error('queue.compare', e, st);
          }
        }
        if (_disposed || generation != _generation) return duplicates;
        if (duplicate) {
          duplicates++;
          continue;
        }
        final lost = matches
            .where(
              (i) =>
                  i.filePath.isEmpty &&
                  i.status == UploadStatus.error &&
                  _items.contains(i),
            )
            .firstOrNull;
        final sig =
            lost?.sig ?? (_sigs.contains(base) ? '$base|${_genKey()}' : base);
        _sigs.add(sig);
        if (lost != null) _items.remove(lost);
        final itemKey = lost?.key ?? _genKey();
        try {
          final path = kIsWeb
              ? f.path
              : await copyToPersistentStorage(f.path, itemKey);
          if (_disposed || generation != _generation) {
            _discard(itemKey);
            return duplicates;
          }
          _items.add(
            UploadQueueItem(
              key: itemKey,
              examId: examId,
              sig: sig,
              filePath: path,
            ),
          );
        } catch (_) {
          if (!_disposed && generation == _generation) {
            if (lost == null) {
              _sigs.remove(sig);
            } else {
              _items.add(lost);
            }
          }
          rethrow;
        }
        // Checkpoint each copied page before the next file picker read.
        saveFailed = !await _persist();
        if (_disposed || generation != _generation) return duplicates;
        _notify();
      }
      if (saveFailed) throw ApiException('تعذّر حفظ طابور الرفع على الجهاز');
    } finally {
      inserted.complete();
      if (!_disposed && generation == _generation) {
        _preparing--;
        _notify();
        unawaited(_pump());
        unawaited(_pump());
      }
    }
    return duplicates;
  }

  void forgetReceipt(String key) {
    _items.removeWhere((x) {
      if (x.key != key || x.status != UploadStatus.ok) return false;
      _sigs.remove(x.sig);
      return true;
    });
    _notify();
  }

  void cancelPending(String key) {
    final idx = _items.indexWhere(
      (item) =>
          item.key == key &&
          (item.status == UploadStatus.wait ||
              item.status == UploadStatus.error),
    );
    if (idx < 0) return;
    final item = _items.removeAt(idx);
    _sigs.remove(item.sig);
    _discard(item.key);
    unawaited(_persist());
    _notify();
  }

  void retryItem(String key) {
    final idx = _items.indexWhere((x) => x.key == key);
    if (idx < 0 ||
        _items[idx].status != UploadStatus.error ||
        _items[idx].filePath.isEmpty) {
      return;
    }
    _items[idx].status = UploadStatus.wait;
    _items[idx].errorMsg = '';
    _persist();
    _notify();
    _pump();
  }

  void retryAllFailedOnOnline() {
    bool changed = false;
    for (final x in _items) {
      if (x.status == UploadStatus.error &&
          x.retryOnReconnect &&
          x.filePath.isNotEmpty) {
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
    if (_disposed ||
        !_online ||
        _owner == null ||
        _preparing > 0 ||
        _running >= 2) {
      return;
    }
    final generation = _generation;
    final idx = _items.indexWhere((x) => x.status == UploadStatus.wait);
    if (idx < 0) return;
    final item = _items[idx];
    _running++;
    item.status = UploadStatus.uploading;
    _notify();

    try {
      if (item.compressedBytes == null) {
        // Decode one camera photo at a time, while allowing two network sends.
        final previous = _compression;
        final finished = Completer<void>();
        _compression = finished.future;
        try {
          await previous;
          if (_disposed || generation != _generation) return;
          if (!_online) throw ApiException(AppStrings.connectionError);
          final raw = await XFile(item.filePath).readAsBytes();
          if (_disposed || generation != _generation) return;
          item.compressedBytes = await compute(
            ImageHelper.compressAnswerJpeg,
            raw,
          );
        } finally {
          finished.complete();
        }
      }
      if (_disposed || generation != _generation) return;
      await _sendWithRetry(item, generation);
      if (_disposed || generation != _generation) return;
      item.compressedBytes = null;
      item.status = UploadStatus.ok;
      if (await _persist()) _discard(item.key);
      _notify();
      if (_disposed || generation != _generation) return;
      late final Timer timer;
      timer = Timer(const Duration(seconds: 6), () {
        _cleanupTimers.remove(timer);
        if (_disposed) return;
        if (_items.remove(item)) _sigs.remove(item.sig);
        _notify();
      });
      _cleanupTimers.add(timer);
    } on ApiException catch (e) {
      if (_disposed || generation != _generation) return;
      item.status = UploadStatus.error;
      final status = e.statusCode;
      item.retryOnReconnect =
          status == null || status >= 500 || status == 429 || status == 408;
      item.errorMsg = e.message;
      await _persist();
      _notify();
    } catch (e) {
      if (_disposed || generation != _generation) return;
      item.status = UploadStatus.error;
      item.retryOnReconnect = false;
      AppLog.error('queue.read', e);
      item.errorMsg = 'تعذّر تجهيز الصورة، أعد اختيارها';
      await _persist();
      _notify();
    }

    if (_disposed || generation != _generation) return;
    _running--;
    _notify();
    if (_running == 0 && !isBusy) {
      onBatchCompleted?.call();
    }
    unawaited(_pump());
  }

  Future<void> _sendWithRetry(UploadQueueItem item, int generation) async {
    ApiException? last;
    final rng = Random();
    for (int t = 0; t < 4; t++) {
      if (_disposed || generation != _generation) return;
      if (!_online) throw ApiException(AppStrings.connectionError);
      try {
        final result = await GradingRepository.instance.uploadPage(
          item.examId,
          item.key,
          item.compressedBytes!,
        );
        if (result['ok'] != true) {
          throw ApiException('لم يؤكد الخادم استلام الصورة');
        }
        return;
      } on ApiException catch (e) {
        if (e.statusCode == 401) rethrow;
        if (e.statusCode != null &&
            e.statusCode! < 500 &&
            e.statusCode != 408 &&
            e.statusCode != 429) {
          rethrow;
        }
        last = e;
      } catch (e) {
        AppLog.error('queue.network', e);
        last = ApiException(AppStrings.connectionError);
      }
      if (t < 3) {
        await Future.delayed(
          Duration(milliseconds: 1500 * (t + 1) + rng.nextInt(800)),
        );
      }
    }
    throw last ?? ApiException('تعذّر الرفع');
  }

  Future<void> replacePage(
    String examId,
    int pageIndex,
    XFile file, {
    String expected = "",
  }) async {
    final generation = _generation;
    if (!_online || _owner == null || _disposed) {
      throw ApiException(AppStrings.connectionError);
    }
    if (_replacing) throw ApiException('انتظر انتهاء الاستبدال الحالي');
    if (isBusy) throw ApiException(AppStrings.waitForUploads);
    _replacing = true;
    try {
      final raw = await file.readAsBytes();
      final bytes = await compute(ImageHelper.compressAnswerJpeg, raw);
      final k = _genKey();
      ApiException? last;
      for (int t = 0; t < 3; t++) {
        if (_disposed || generation != _generation || !_online) {
          throw ApiException(AppStrings.connectionError);
        }
        try {
          final result = await GradingRepository.instance.replacePage(
            examId,
            pageIndex,
            k,
            bytes,
            expected: expected,
          );
          if (result['ok'] != true) {
            throw ApiException('لم يؤكد الخادم استبدال الصورة');
          }
          last = null;
          break;
        } on ApiException catch (e) {
          if (e.statusCode == 401 ||
              (e.statusCode != null &&
                  e.statusCode! < 500 &&
                  e.statusCode != 408 &&
                  e.statusCode != 429)) {
            rethrow;
          }
          last = e;
        } catch (e) {
          AppLog.error('queue.network', e);
          last = ApiException(AppStrings.connectionError);
        }
        if (t < 2) await Future.delayed(Duration(milliseconds: 1200 * (t + 1)));
      }
      if (last != null) throw last;
    } finally {
      if (generation == _generation) {
        _replacing = false;
        _notify();
      }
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
    onBatchCompleted = null;
    for (final t in _cleanupTimers) {
      t.cancel();
    }
    _cleanupTimers.clear();
    super.dispose();
  }

  void clear() {
    _generation++;
    onBatchCompleted = null;
    for (final t in _cleanupTimers) {
      t.cancel();
    }
    _cleanupTimers.clear();
    for (final item in _items) {
      if (item.status != UploadStatus.ok) _discard(item.key);
    }
    _items.clear();
    _sigs.clear();
    _running = 0;
    _preparing = 0;
    _replacing = false;
    _persist();
    _notify();
  }
}
