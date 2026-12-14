import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class SelfVoiceRecorderService {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  String? _lastPath;
  bool _isRecording = false;

  bool get isRecording => _isRecording;
  String? get lastPath => _lastPath;

  Future<bool> startRecording(String questionId) async {
    try {
      await stopPlayback();
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) return false;
      final dir = await getTemporaryDirectory();
      final safeId = questionId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final filePath = '${dir.path}/self_rec_$safeId.m4a';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 96000,
          sampleRate: 44100,
        ),
        path: filePath,
      );
      _lastPath = filePath;
      _isRecording = true;
      return true;
    } catch (e) {
      debugPrint('SelfVoiceRecorderService start error: $e');
      _isRecording = false;
      return false;
    }
  }

  Future<String?> stopRecording() async {
    try {
      if (!_isRecording) return _lastPath;
      final path = await _recorder.stop();
      _isRecording = false;
      if (path != null && path.isNotEmpty) {
        _lastPath = path;
      }
      return _lastPath;
    } catch (e) {
      debugPrint('SelfVoiceRecorderService stop error: $e');
      _isRecording = false;
      return null;
    }
  }

  Future<bool> playRecording({
    double speed = 1.0,
    VoidCallback? onComplete,
  }) async {
    final path = _lastPath;
    if (path == null || (!kIsWeb && !File(path).existsSync())) return false;
    try {
      await _player.stop();
      await _player.setFilePath(path);
      await _player.setSpeed(speed);
      await _playerSub?.cancel();
      _playerSub = _player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          onComplete?.call();
        }
      });
      await _player.play();
      return true;
    } catch (e) {
      debugPrint('SelfVoiceRecorderService play error: $e');
      return false;
    }
  }

  Future<void> setSpeed(double speed) async {
    try {
      await _player.setSpeed(speed);
    } catch (_) {
      // تغيير السرعة غير حرج: نتجاهل الفشل إن لم يدعمه المشغّل الحالي.
    }
  }

  Future<void> stopPlayback() async {
    try {
      await _player.stop();
    } catch (_) {
      // الإيقاف غير حرج: المشغّل قد يكون متوقفًا أو مُتخلَّصًا منه أصلًا.
    }
  }

  StreamSubscription<PlayerState>? _playerSub;

  void dispose() {
    _playerSub?.cancel();
    _recorder.dispose();
    _player.dispose();
  }
}
