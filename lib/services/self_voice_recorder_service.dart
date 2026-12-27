import 'package:imtihanani/core/utils/app_log.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class SelfVoiceRecorderService {
  bool _disposed = false;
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
      AppLog.error('SelfVoiceRecorderService start error', e);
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
      AppLog.error('SelfVoiceRecorderService stop error', e);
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
      if (_disposed) return false;
      _playerSub = _player.playerStateStream.listen((state) {
        if (!_disposed && state.processingState == ProcessingState.completed) {
          onComplete?.call();
        }
      });
      await _player.play();
      return true;
    } catch (e) {
      AppLog.error('SelfVoiceRecorderService play error', e);
      return false;
    }
  }

  Future<void> setSpeed(double speed) async {
    try {
      await _player.setSpeed(speed);
    } catch (error, stack) {
      AppLog.error('self_voice_recorder_service', error, stack);
    }
  }

  Future<void> stopPlayback() async {
    try {
      await _player.stop();
    } catch (error, stack) {
      AppLog.error('self_voice_recorder_service', error, stack);
    }
  }

  StreamSubscription<PlayerState>? _playerSub;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _playerSub?.cancel();
    _recorder.dispose();
    _player.dispose();
  }
}
