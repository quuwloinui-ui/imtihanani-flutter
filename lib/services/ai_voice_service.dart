import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

class AiVoiceService {
  AiVoiceService();

  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();

  final ValueNotifier<bool> isSpeaking = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isListening = ValueNotifier<bool>(false);

  bool _ttsInit = false;
  bool _sttAvailable = false;
  bool _disposed = false;

  Future<void> _ensureTts() async {
    if (_ttsInit || _disposed) return;
    _ttsInit = true;
    try {
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(0.48);
      await _tts.setPitch(1.02);
      final langs = await _tts.getLanguages;
      if (langs is List) {
        final strLangs = langs.map((e) => e.toString()).toList();
        if (strLangs.contains('ar-IQ')) {
          await _tts.setLanguage('ar-IQ');
        } else if (strLangs.contains('ar-SA')) {
          await _tts.setLanguage('ar-SA');
        } else {
          final ar = strLangs.firstWhere(
            (l) => l.toLowerCase().startsWith('ar'),
            orElse: () => 'ar',
          );
          await _tts.setLanguage(ar);
        }
      } else {
        await _tts.setLanguage('ar-SA');
      }
      _tts.setStartHandler(() {
        if (!_disposed) isSpeaking.value = true;
      });
      _tts.setCompletionHandler(() {
        if (!_disposed) isSpeaking.value = false;
      });
      _tts.setCancelHandler(() {
        if (!_disposed) isSpeaking.value = false;
      });
      _tts.setErrorHandler((_) {
        if (!_disposed) isSpeaking.value = false;
      });
    } catch (_) {}
  }

  static String cleanForSpeech(String raw) {
    return raw
        .replaceAll(RegExp(r'[\*#_`~•✦🎯🔥⚡🧠🔍📅🏆⚔️🎓💪✨📷⏳]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> speak(String text) async {
    final cleaned = cleanForSpeech(text);
    if (cleaned.isEmpty || _disposed) return;
    await stopListening();
    await _ensureTts();
    try {
      await _tts.stop();
      isSpeaking.value = true;
      await _tts.speak(cleaned);
    } catch (_) {
      if (!_disposed) isSpeaking.value = false;
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
    if (!_disposed) isSpeaking.value = false;
  }

  Future<bool> startListening({
    required void Function(String text, bool isFinal) onResult,
  }) async {
    if (_disposed) return false;
    await stopSpeaking();
    try {
      if (!_sttAvailable) {
        _sttAvailable = await _stt.initialize(
          onStatus: (status) {
            if (!_disposed &&
                (status == 'done' || status == 'notListening')) {
              isListening.value = false;
            }
          },
          onError: (_) {
            if (!_disposed) isListening.value = false;
          },
        );
      }
      if (!_sttAvailable) return false;
      isListening.value = true;
      await _stt.listen(
        localeId: 'ar_IQ',
        listenMode: ListenMode.dictation,
        partialResults: true,
        onResult: (res) {
          if (_disposed) return;
          onResult(res.recognizedWords, res.finalResult);
          if (res.finalResult) {
            isListening.value = false;
          }
        },
      );
      return true;
    } catch (_) {
      if (!_disposed) isListening.value = false;
      return false;
    }
  }

  Future<void> stopListening() async {
    try {
      if (_stt.isListening) {
        await _stt.stop();
      }
    } catch (_) {}
    if (!_disposed) isListening.value = false;
  }

  void dispose() {
    _disposed = true;
    _tts.stop();
    _stt.stop();
    isSpeaking.dispose();
    isListening.dispose();
  }
}
