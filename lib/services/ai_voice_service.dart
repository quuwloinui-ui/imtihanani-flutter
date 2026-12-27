import 'package:imtihanani/core/utils/app_log.dart';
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
  int _speakGen = 0;

  static int _voiceQualityScore(Map<dynamic, dynamic> v) {
    final name = (v['name'] ?? '').toString().toLowerCase();
    final loc = (v['locale'] ?? '').toString().toLowerCase();
    var score = 0;
    if (loc.contains('iq')) score += 40;
    if (loc.contains('sa') || loc.contains('eg') || loc.contains('jo')) {
      score += 25;
    }
    if (name.contains('neural') ||
        name.contains('natural') ||
        name.contains('wavenet') ||
        name.contains('studio') ||
        name.contains('enhanced') ||
        name.contains('premium')) {
      score += 50;
    }
    return score;
  }

  Future<void> _ensureTts() async {
    if (_ttsInit || _disposed) return;
    _ttsInit = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(kIsWeb ? 0.96 : 0.50);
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
            orElse: () => 'ar-SA',
          );
          await _tts.setLanguage(ar);
        }
      } else {
        await _tts.setLanguage('ar-SA');
      }
      try {
        final voices = await _tts.getVoices;
        if (voices is List) {
          final arVoices = voices.whereType<Map>().where((v) {
            final loc = (v['locale'] ?? '').toString().toLowerCase();
            return loc.startsWith('ar');
          }).toList();
          if (arVoices.isNotEmpty) {
            arVoices.sort(
              (a, b) => _voiceQualityScore(b).compareTo(_voiceQualityScore(a)),
            );
            final best = arVoices.first;
            final name = (best['name'] ?? '').toString();
            final locale = (best['locale'] ?? '').toString();
            if (name.isNotEmpty && locale.isNotEmpty) {
              await _tts.setVoice({'name': name, 'locale': locale});
            }
          }
        }
      } catch (error, stack) {
        AppLog.error('ai_voice_service', error, stack);
      }

      _tts.setCancelHandler(() {
        if (!_disposed) isSpeaking.value = false;
      });
      _tts.setErrorHandler((_) {
        if (!_disposed) isSpeaking.value = false;
      });
    } catch (error, stack) {
      AppLog.error('ai_voice_service', error, stack);
    }
  }

  static String cleanForSpeech(String raw) {
    return raw
        .replaceAll('Δ', ' دلتا ')
        .replaceAll('°C', ' درجة سيليزية ')
        .replaceAll('°K', ' كلفن ')
        .replaceAll('μF', ' مايكرو فاراد ')
        .replaceAll('mH', ' ملي هنري ')
        .replaceAll('Ω', ' أوم ')
        .replaceAll('≈', ' يساوي تقريباً ')
        .replaceAll('≠', ' لا يساوي ')
        .replaceAll('≤', ' أصغر أو يساوي ')
        .replaceAll('≥', ' أكبر أو يساوي ')
        .replaceAll('√', ' جذر ')
        .replaceAll('±', ' موجب أو سالب ')
        .replaceAll('←', ' يعطي ')
        .replaceAll('→', ' يعطي ')
        .replaceAll('×', ' ضرب ')
        .replaceAll('÷', ' تقسيم ')
        .replaceAll('=', ' يساوي ')
        .replaceAll('²', ' تربيع ')
        .replaceAll('³', ' تكعيب ')
        .replaceAll(
          RegExp(r'[\*#_`~•✦🎯🔥⚡🧠🔍📅🏆⚔️🎓💪✨📷⏳🎙️✅❌💡📌📝]'),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<String> _splitSentences(String text) {
    final rawParts = text.split(RegExp(r'(?<=[.!؟،\n])\s+'));
    final chunks = <String>[];
    var buf = '';
    for (final p in rawParts) {
      final t = p.trim();
      if (t.isEmpty) continue;
      if ((buf.length + t.length) < 140) {
        buf = buf.isEmpty ? t : '$buf، $t';
      } else {
        if (buf.isNotEmpty) chunks.add(buf);
        buf = t;
      }
    }
    if (buf.isNotEmpty) chunks.add(buf);
    return chunks.isEmpty && text.isNotEmpty ? [text] : chunks;
  }

  Future<void> speak(String text, {VoidCallback? onComplete}) async {
    final cleaned = cleanForSpeech(text);
    if (cleaned.isEmpty || _disposed) return;
    final gen = ++_speakGen;
    await stopListening();
    await _ensureTts();
    try {
      await _tts.stop();
      if (_disposed || gen != _speakGen) return;
      isSpeaking.value = true;
      final parts = _splitSentences(cleaned);
      for (var i = 0; i < parts.length; i++) {
        if (_disposed || gen != _speakGen) break;
        await _tts.speak(parts[i]);
        if (i < parts.length - 1 && !_disposed && gen == _speakGen) {
          await Future.delayed(const Duration(milliseconds: 90));
        }
      }
      if (!_disposed && gen == _speakGen) {
        isSpeaking.value = false;
        onComplete?.call();
      }
    } catch (_) {
      if (!_disposed && gen == _speakGen) isSpeaking.value = false;
    }
  }

  Future<void> stopSpeaking() async {
    _speakGen++;
    try {
      await _tts.stop();
    } catch (error, stack) {
      AppLog.error('ai_voice_service', error, stack);
    }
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
            if (!_disposed && (status == 'done' || status == 'notListening')) {
              isListening.value = false;
            }
          },
          onError: (_) {
            if (!_disposed) isListening.value = false;
          },
        );
      }
      if (_disposed || !_sttAvailable) return false;
      isListening.value = true;
      await _stt.listen(
        listenOptions: SpeechListenOptions(
          localeId: 'ar-IQ',
          partialResults: true,
          pauseFor: const Duration(seconds: 3),
        ),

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
    } catch (error, stack) {
      AppLog.error('ai_voice_service', error, stack);
    }
    if (!_disposed) isListening.value = false;
  }

  void dispose() {
    _disposed = true;
    _speakGen++;
    _tts.stop();
    _stt.cancel();
    isSpeaking.dispose();
    isListening.dispose();
  }
}
