import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/utils/app_log.dart';
import 'student_intent.dart';

class LocalKbHit {
  const LocalKbHit({
    required this.id,
    required this.subject,
    required this.docType,
    required this.pageNum,
    required this.rawText,
    required this.solutionNotes,
    required this.bm25,
    required this.coverage,
    required this.score,
    required this.matchedKeywords,
    required this.totalKeywords,
    this.qualityScore = 1.0,
  });

  final int id;
  final String subject;
  final String docType;
  final int pageNum;
  final String rawText;
  final String solutionNotes;
  final double bm25;
  final double coverage;
  final double score;
  final int matchedKeywords;
  final int totalKeywords;
  final double qualityScore;

  bool get hasSolutionNotes => solutionNotes.trim().isNotEmpty;
}

class LocalKbResult {
  const LocalKbResult({
    required this.mode,
    required this.answeredLocally,
    this.answer,
    this.subject,
    this.docType,
    this.pageNum,
    this.confidence = 0,
    this.solutionNotes = '',
    this.contextBlocks = const [],
    this.sources = const [],
    this.intent = StudentIntent.none,
  });

  /// 'out_of_scope' | 'local_answer' | 'gemini_fallback'
  final String mode;
  final bool answeredLocally;
  final String? answer;
  final String? subject;
  final String? docType;
  final int? pageNum;
  final double confidence;
  final String solutionNotes;
  final List<String> contextBlocks;
  final List<LocalKbHit> sources;

  /// نية الطالب المكتشفة (اشرح/بسّط/لخّص...). تُرسل للخادم ليكتب الرد بالأسلوب المناسب.
  final StudentIntent intent;
}

class LocalKbService {
  LocalKbService._();
  static final LocalKbService instance = LocalKbService._();

  static const String _assetDbPath = 'assets/db/imtihanani_kb.db';
  static const List<String> _legacyDbFileNames = [
    'imtihanani_kb_v1.db',
    'imtihanani_kb_v2.db',
  ];
  static const String _localDbFileName = 'imtihanani_kb_v3.db';
  static const int _expectedDbVersion = 3;

  static final RegExp _tashkeelRe =
      RegExp(r'[\u0617-\u061A\u064B-\u0652\u0670\u0640]');
  static final RegExp _alefRe = RegExp(r'[أإآٱ]');
  static final RegExp _nonWordRe = RegExp(r'[^\w\s\u0600-\u06FF]');
  static final RegExp _multiSpaceRe = RegExp(r'\s+');
  static final RegExp _bidiAndNoiseRe = RegExp(
    r'[\u200e\u200f\u202a-\u202e\u2066-\u2069\ufeff\u00ad\ufffd\uE000-\uF8FF]',
  );

  static const Set<String> _stopWords = {
    'ما',
    'هو',
    'هي',
    'هم',
    'هل',
    'من',
    'في',
    'على',
    'الى',
    'إلى',
    'عن',
    'عرف',
    'وضح',
    'اشرح',
    'اذكر',
    'علل',
    'كيف',
    'متى',
    'اين',
    'أين',
    'لماذا',
    'بماذا',
    'كم',
    'بين',
    'بيّن',
    'تحدث',
    'اكتب',
    'سؤال',
    'جواب',
    'يعني',
    'معنى',
    'تعريف',
    'الفرق',
    'بينهما',
    'منهج',
    'السادس',
    'كتاب',
    'ملزمة',
    'ملزمه',
    'ملاحظه',
    'ملاحظة',
    'ملاحظات',
    'الحل',
    'حل',
    // Iraqi dialect & conversational fillers
    'شلون',
    'شني',
    'شنو',
    'شكد',
    'وين',
    'ليش',
    'يمتى',
    'هسه',
    'اريد',
    'اكو',
    'ماكو',
    'كلي',
    'گلي',
    'عفيه',
    'ممكن',
    'تكدر',
    'تگدر',
    'احل',
    'نحل',
    'تحل',
    'يحل',
    'اسوي',
    'نسوي',
    'طريقه',
    'طريقة',
    'مساله',
    'مسألة',
    'مسائل',
    'هذا',
    'هذه',
    'الذي',
    'التي',
    'الذين',
    'بشنو',
    'لويش',
    // Common English stopwords
    'what',
    'is',
    'are',
    'the',
    'how',
    'to',
    'define',
    'explain',
    'in',
    'of',
    'and',
    'or',
    'for',
    'an',
  };

  /// كلمات التوقف بعد التطبيع نفسه الذي يُطبَّق على السؤال (على→علي، مسألة→مساله ...)
  /// وإلا لا تتطابق وتبقى كلمات حشو تُضعف نسبة التطابق.
  static final Set<String> _stopWordsNorm = {
    for (final w in _stopWords) normalizeAr(w),
  };

  static const Set<String> _solutionIntentKeywords = {
    'حل',
    'احل',
    'نحل',
    'ملاحظه',
    'ملاحظة',
    'ملاحظات',
    'خطوه',
    'خطوة',
    'خطوات',
    'طريقه',
    'طريقة',
    'مساله',
    'مسألة',
    'مسائل',
    'فكره',
    'فكرة',
    'وزاري',
    'وزاريات',
    'تنبيه',
    'قانون',
    'قاعده',
    'قاعدة',
    'انتبه',
  };

  /// Bidirectional curriculum synonyms, morphological families, and English-Arabic terms.
  static const Map<String, List<String>> _termSynonyms = {
    'مشتقه': ['مشتقه', 'اشتقاق', 'مشتق', 'تفاضل'],
    'اشتقاق': ['اشتقاق', 'مشتقه', 'مشتق', 'تفاضل'],
    'مشتق': ['مشتق', 'مشتقه', 'اشتقاق', 'تفاضل'],
    'تفاضل': ['تفاضل', 'مشتقه', 'اشتقاق'],
    'تكامل': ['تكامل', 'مكامل'],
    'اتزان': ['اتزان', 'توازن'],
    'متسعه': ['متسعه', 'متسعات', 'سعه'],
    'متسعات': ['متسعات', 'متسعه', 'سعه'],
    'ترانزستور': ['ترانزستور', 'ترانزستورات', 'مضخم'],
    'انقسام': ['انقسام', 'خيطي', 'اختزالي'],
    'تكاثر': ['تكاثر', 'جنسي', 'لاجنسي'],
    'وراثه': ['وراثه', 'مندل', 'جينات', 'اليلات'],
    'حث': ['حث', 'كهرومغناطيسي', 'فراداي'],
    'ثرموداينمك': ['ثرموداينمك', 'انثالبي', 'انتروبي', 'كبس'],
    'بفر': ['بفر', 'ايون مشترك', 'هيدروجيني'],
    'نفي': ['نفي', 'ليس'],
    'استفهام': ['استفهام', 'همزه', 'هل'],
    'توكيد': ['توكيد', 'لفظي', 'معنوي'],
    'تقديم': ['تقديم', 'تاخير', 'وجوبا', 'جوازا'],
    // English <-> Arabic curriculum terms
    'transistor': ['ترانزستور', 'ترانزستورات', 'مضخم'],
    'atp': ['ادينوسين', 'فوسفات', 'طاقه', 'atp'],
    'dna': ['حامض نووي', 'نووي', 'وراثه', 'dna'],
    'rna': ['حامض نووي', 'رايبي', 'rna'],
    'cell': ['خليه', 'خلايا', 'cell'],
    'mitochondria': ['مايتوكوندريا', 'بيوت الطاقه'],
    'ribosome': ['رايبوسومات', 'رايبوسوم'],
    'osmosis': ['تناضح'],
    'mitosis': ['انقسام خيطي', 'خيطي'],
    'meiosis': ['انقسام اختزالي', 'اختزالي'],
    'capacitor': ['متسعه', 'متسعات'],
    'inductor': ['محث', 'ملف'],
    'equilibrium': ['اتزان'],
    'enthalpy': ['انثالبي'],
    'entropy': ['انتروبي'],
    'ph': ['هيدروجيني', 'حامضيه', 'ph'],
    'buffer': ['بفر'],
    'derivative': ['مشتقه', 'اشتقاق', 'تفاضل'],
    'integral': ['تكامل'],
    'complex': ['مركبه', 'مركب', 'complex'],
    'faraday': ['فراداي', 'حث'],
    'ohm': ['اوم', 'مقاومه'],
    'diffraction': ['حيود'],
    'interference': ['تداخل'],
  };

  Database? _db;
  Future<Database>? _initFuture;
  Map<String, String> _config = {};

  bool get isSupported => !kIsWeb;

  @visibleForTesting
  Future<void> initForTest(Database db) async {
    _db = db;
    _initFuture = Future.value(db);
    final cfgRows = await db.rawQuery('SELECT key, value FROM config');
    _config = {
      for (final row in cfgRows)
        (row['key'] ?? '').toString(): (row['value'] ?? '').toString(),
    };
  }

  @visibleForTesting
  void resetForTest() {
    _db = null;
    _initFuture = null;
    _config = {};
  }

  Future<Database> _getDb() {
    if (kIsWeb) {
      return Future.error(
        UnsupportedError('LocalKbService is not supported on Web.'),
      );
    }
    if (_db != null && _db!.isOpen) return Future.value(_db!);
    return _initFuture ??= _openOrCopyDb();
  }

  Future<void> _copyAssetDb(String dbPath) async {
    await Directory(p.dirname(dbPath)).create(recursive: true);
    final tmpFile = File('$dbPath.tmp');
    final byteData = await rootBundle.load(_assetDbPath);
    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    await tmpFile.writeAsBytes(bytes, flush: true);
    await tmpFile.rename(dbPath);
  }

  Future<Database> _openOrCopyDb() async {
    try {
      final dbDir = await getDatabasesPath();
      for (final legacyName in _legacyDbFileNames) {
        final legacyFile = File(p.join(dbDir, legacyName));
        if (await legacyFile.exists()) {
          try {
            await legacyFile.delete();
          } catch (e, st) { AppLog.error('local_kb_service', e, st); }
        }
      }

      final dbPath = p.join(dbDir, _localDbFileName);
      final file = File(dbPath);
      final exists = await file.exists();
      final length = exists ? await file.length() : 0;

      if (!exists || length == 0) {
        await _copyAssetDb(dbPath);
      }

      var db = await openDatabase(dbPath, readOnly: true);
      final versionRows = await db.rawQuery('PRAGMA user_version');
      final currentVersion = (versionRows.isNotEmpty
              ? (versionRows.first.values.first as num?)?.toInt()
              : 0) ??
          0;
      if (currentVersion < _expectedDbVersion) {
        await db.close();
        await _copyAssetDb(dbPath);
        db = await openDatabase(dbPath, readOnly: true);
      }

      final cfgRows = await db.rawQuery('SELECT key, value FROM config');
      _config = {
        for (final row in cfgRows)
          (row['key'] ?? '').toString(): (row['value'] ?? '').toString(),
      };
      _db = db;
      return db;
    } catch (e, st) {
      _initFuture = null;
      AppLog.error('local_kb.init', e, st);
      rethrow;
    }
  }

  /// Strips bidirectional control chars, U+FFFD, and PUA glyphs for clean UI display.
  static String cleanDisplayText(String text) {
    if (text.isEmpty) return '';
    return text
        .replaceAll(_bidiAndNoiseRe, '')
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .trim();
  }

  static String normalizeAr(String text) {
    var s = text.toLowerCase().replaceAll(_tashkeelRe, '');
    s = s.replaceAll(_alefRe, 'ا');
    s = s.replaceAll('ى', 'ي').replaceAll('ة', 'ه');
    s = s.replaceAll(_nonWordRe, ' ');
    s = s.replaceAll(_multiSpaceRe, ' ').trim();
    return s;
  }

  /// Lightweight Arabic/English stemmer to improve morphological matching.
  static String stemAr(String token) {
    if (token.length < 4) return token;
    if (RegExp(r'^[a-z0-9]+$').hasMatch(token)) {
      if (token.length > 4 && token.endsWith('s') && !token.endsWith('ss')) {
        return token.substring(0, token.length - 1);
      }
      return token;
    }

    var s = token;
    const longPrefixes = ['وال', 'فال', 'بال', 'كال', 'لال', 'لل', 'ال'];
    for (final pre in longPrefixes) {
      if (s.startsWith(pre) && s.length - pre.length >= 3) {
        s = s.substring(pre.length);
        break;
      }
    }
    if (s == token && s.length >= 5) {
      const shortPrefixes = ['و', 'ف', 'ب', 'ك', 'ل', 'ي', 'ت', 'ن', 'م'];
      for (final pre in shortPrefixes) {
        if (s.startsWith(pre) && s.length - 1 >= 3) {
          s = s.substring(1);
          break;
        }
      }
    }

    const suffixes = [
      'ات',
      'ون',
      'ين',
      'ان',
      'يه',
      'ها',
      'هم',
      'هن',
      'كم',
      'نا',
      'ه',
      'ي',
    ];
    for (final suf in suffixes) {
      if (s.endsWith(suf) && s.length - suf.length >= 3) {
        s = s.substring(0, s.length - suf.length);
        break;
      }
    }
    return s;
  }

  static List<String> expandTermVariants(String kw) {
    final variants = <String>{kw};
    if (kw.length > 3 && kw.startsWith('ال')) {
      variants.add(kw.substring(2));
    }
    final stem = stemAr(kw);
    if (stem.length >= 3) {
      variants.add(stem);
    }

    final directSyns = _termSynonyms[kw] ?? _termSynonyms[stem];
    if (directSyns != null) {
      for (final syn in directSyns) {
        final normSyn = normalizeAr(syn);
        if (normSyn.isNotEmpty) {
          variants.add(normSyn);
        }
      }
    }
    return variants.toList();
  }

  static List<String> extractKeywords(String query) {
    final norm = normalizeAr(query);
    if (norm.isEmpty) return const [];
    final seen = <String>{};
    final result = <String>[];
    for (final token in norm.split(' ')) {
      if (token.length >= 2 &&
          !_stopWords.contains(token) &&
          !_stopWordsNorm.contains(token) &&
          !StudentIntentDetector.isFiller(token)) {
        if (seen.add(token)) {
          result.add(token);
        }
      }
    }
    return result;
  }

  static bool hasSolutionIntent(String query) {
    final tokens = normalizeAr(query).split(' ').toSet();
    return _solutionIntentKeywords
        .any((k) => tokens.contains(normalizeAr(k)));
  }

  bool isOutOfScope(String query) {
    final normQ = normalizeAr(query);
    if (normQ.isEmpty) return false;
    final rawKw = _config['out_of_scope_keywords'] ??
        'سياسة,انتخابات,برلمان,حكومة,وزير,رئيس,حرب,صحافة,أخبار,عاجل,رياضة,كرة قدم,مباراة,بورصة,عملات';
    for (final k in rawKw.split(',')) {
      final nk = normalizeAr(k);
      if (nk.isNotEmpty && normQ.contains(nk)) {
        return true;
      }
    }
    return false;
  }

  static String sourcePrefix(String docType) {
    if (docType == 'malzama') return 'ملزمة';
    if (docType == 'wazariat') return 'وزاريات';
    return 'كتاب';
  }

  static String formatSourceLabel(String subject, String docType) {
    if (subject.startsWith('ملزمة') || subject.startsWith('وزاريات')) {
      return subject;
    }
    return '${sourcePrefix(docType)} $subject';
  }

  /// Unwraps PDF line breaks and extracts a concise, focused 1-3 sentence answer instead of a raw page snippet.
  static String extractRelevantAnswer(
    String rawText,
    List<String> keywords, {
    int maxLength = 380,
  }) {
    final cleaned = cleanDisplayText(rawText);
    if (cleaned.isEmpty) return '';

    final rawLines = cleaned
        .split('\n')
        .map((l) => l.trim())
        .where((l) =>
            l.isNotEmpty &&
            !RegExp(r'^(صفحة\s*\d+|\d+)$').hasMatch(l))
        .toList();
    if (rawLines.isEmpty) return '';

    // Unwrap soft PDF line breaks into logical paragraphs/items
    final paragraphs = <String>[];
    final pBuf = StringBuffer();
    final structuralStartRe = RegExp(
      r'^(س[/:\-]|ج[/:\-]|ملاحظة|تعريف|قانون|مثال|علل|سؤال|الجواب|الحل|\d+[-.)•]|[-•])',
    );
    for (final line in rawLines) {
      final endsSentence = pBuf.isNotEmpty &&
          RegExp(r'[.؟!:]$').hasMatch(pBuf.toString().trim());
      if (pBuf.isNotEmpty &&
          (structuralStartRe.hasMatch(line) || endsSentence)) {
        paragraphs.add(pBuf.toString().trim());
        pBuf.clear();
      }
      if (pBuf.isNotEmpty) pBuf.write(' ');
      pBuf.write(line);
    }
    if (pBuf.isNotEmpty) {
      paragraphs.add(pBuf.toString().trim());
    }

    // Split paragraphs into clean sentences for pinpoint extraction
    final units = <String>[];
    for (final para in paragraphs) {
      if (para.length <= 240) {
        units.add(para);
      } else {
        final parts = para
            .split(RegExp(r'(?<=[.؟!])\s+'))
            .map((e) => e.trim())
            .where((e) => e.length >= 12);
        units.addAll(parts);
      }
    }
    if (units.isEmpty) return _truncateCleanly(cleaned, maxLength);

    final expandedPerKw = keywords.map(expandTermVariants).toList();
    var bestIdx = 0;
    var bestScore = -1.0;

    for (var i = 0; i < units.length; i++) {
      final normUnit = normalizeAr(units[i]);
      if (normUnit.length < 10) continue;

      var matched = 0.0;
      for (final variants in expandedPerKw) {
        if (variants.any((v) => normUnit.contains(v))) {
          matched += 1.0;
        }
      }
      var bonus = 0.0;
      if (units[i].contains(':') ||
          units[i].contains('تعريف') ||
          units[i].contains('قانون') ||
          units[i].contains('هو ') ||
          units[i].contains('هي ') ||
          units[i].contains('الجواب') ||
          units[i].contains('لأن')) {
        bonus += 0.45;
      }
      if (units[i].length < 28) bonus -= 0.30;

      final score = matched + bonus;
      if (score > bestScore) {
        bestScore = score;
        bestIdx = i;
      }
    }

    final out = StringBuffer(units[bestIdx]);
    for (var j = bestIdx + 1; j < units.length && j <= bestIdx + 2; j++) {
      if (out.length + units[j].length + 2 <= maxLength) {
        out.write('\n${units[j]}');
      } else {
        break;
      }
    }
    return _truncateCleanly(out.toString(), maxLength);
  }

  static String _truncateCleanly(String text, int maxLength) {
    if (text.length <= maxLength) return text;
    final cut = text.substring(0, maxLength);
    final lastBreak = cut.lastIndexOf(RegExp(r'[\n.،؛]'));
    if (lastBreak > maxLength * 0.55) {
      return '${cut.substring(0, lastBreak + 1).trim()}…';
    }
    final lastSpace = cut.lastIndexOf(' ');
    if (lastSpace > maxLength * 0.55) {
      return '${cut.substring(0, lastSpace).trim()}…';
    }
    return '${cut.trim()}…';
  }

  /// يقطّع نصاً إلى نقاط قصيرة (للتلخيص والحفظ). يعيد النص كما هو إن لم يتجزأ.
  static String _asBullets(String text, {int maxItems = 4}) {
    final parts = text
        .split(RegExp(r'\n+|(?<=[.؟!؛])\s+'))
        .map((e) => e.trim())
        .where((e) => e.length >= 8)
        .toList();
    if (parts.length < 2) return text;
    return parts
        .take(maxItems)
        .map((e) => '• ${e.replaceAll(RegExp(r'…+$'), '').trim()}')
        .join('\n');
  }

  /// يستخرج مثالاً من نص الصفحة إن وُجد، وإلا يعيد نصاً فارغاً.
  static String _extractExample(String rawText) {
    final cleaned = cleanDisplayText(rawText);
    final m = RegExp('مثال').firstMatch(cleaned);
    if (m == null) return '';
    var start = cleaned.lastIndexOf('\n', m.start);
    if (start < 0) start = 0;
    return _truncateCleanly(cleaned.substring(start).trim(), 520);
  }

  /// يختار طول وشكل المقطع المحلي حسب ما طلبه الطالب.
  static String formatSnippetForIntent(
    String rawText,
    List<String> keywords,
    StudentIntent intent,
  ) {
    if (intent == StudentIntent.simplify) {
      return extractRelevantAnswer(rawText, keywords, maxLength: 230);
    }
    if (intent == StudentIntent.summarize || intent == StudentIntent.memorize) {
      return _asBullets(
        extractRelevantAnswer(rawText, keywords, maxLength: 520),
      );
    }
    if (intent == StudentIntent.define) {
      return extractRelevantAnswer(rawText, keywords, maxLength: 280);
    }
    if (intent == StudentIntent.reason) {
      return extractRelevantAnswer(rawText, keywords, maxLength: 420);
    }
    if (intent == StudentIntent.example) {
      return _extractExample(rawText);
    }
    if (intent == StudentIntent.explain ||
        intent == StudentIntent.compare ||
        intent == StudentIntent.solve) {
      return extractRelevantAnswer(rawText, keywords, maxLength: 700);
    }
    return extractRelevantAnswer(rawText, keywords, maxLength: 380);
  }

  static String _leadFor(StudentIntent intent) {
    if (intent == StudentIntent.summarize || intent == StudentIntent.memorize) {
      return 'ملخص نقاط من';
    }
    if (intent == StudentIntent.simplify) return 'مختصر سريع من';
    if (intent == StudentIntent.example) return 'مثال من';
    if (intent == StudentIntent.define) return 'التعريف بحسب';
    return 'بحسب';
  }

  Future<List<LocalKbHit>> searchLocal(
    String query, {
    String? subjectFilter,
    String? docTypeFilter,
    int limit = 5,
  }) async {
    if (!isSupported) return const [];
    final keywords = extractKeywords(query);
    if (keywords.isEmpty) return const [];

    try {
      final db = await _getDb();
      final solIntent = hasSolutionIntent(query);
      final expandedTokens = <String>{};
      final keywordVariants = <List<String>>[];

      for (final kw in keywords.take(8)) {
        final variants = expandTermVariants(kw);
        keywordVariants.add(variants);
        for (final v in variants) {
          for (final part in v.split(' ')) {
            if (part.length >= 2) {
              expandedTokens.add('"$part"');
              if (part.length >= 3 && !part.contains(' ')) {
                expandedTokens.add('$part*');
              }
            }
          }
        }
      }

      final ftsQuery = expandedTokens.join(' OR ');
      if (ftsQuery.isEmpty) return const [];

      final sql = StringBuffer('''
        SELECT c.id, c.subject, c.page_num, c.raw_text, c.norm_text,
               COALESCE(c.doc_type, 'book') AS doc_type,
               COALESCE(c.solution_notes, '') AS solution_notes,
               COALESCE(c.norm_notes, '') AS norm_notes,
               COALESCE(c.quality_score, 1.0) AS quality_score,
               bm25(chunks_fts, 1.5, 1.0, 2.0) AS rank
        FROM chunks_fts
        JOIN chunks c ON c.id = chunks_fts.rowid
        WHERE chunks_fts MATCH ?
      ''');

      final args = <Object>[ftsQuery];
      if (subjectFilter != null && subjectFilter.trim().isNotEmpty) {
        sql.write(' AND c.subject LIKE ?');
        args.add('%${subjectFilter.trim()}%');
      }
      if (docTypeFilter != null && docTypeFilter.trim().isNotEmpty) {
        sql.write(' AND c.doc_type = ?');
        args.add(docTypeFilter.trim());
      }
      sql.write(' ORDER BY rank LIMIT ?');
      args.add(limit * 6);

      final rows = await db.rawQuery(sql.toString(), args);
      final hits = <LocalKbHit>[];

      for (final r in rows) {
        final normText = (r['norm_text'] ?? '').toString();
        final normNotes = (r['norm_notes'] ?? '').toString();
        final combinedNorm = '$normText $normNotes';
        var matched = 0;
        for (final variants in keywordVariants) {
          if (variants.any((v) => combinedNorm.contains(v))) {
            matched++;
          }
        }
        final coverage = matched / keywordVariants.length;
        final solNotes = cleanDisplayText((r['solution_notes'] ?? '').toString());
        final hasNotes = solNotes.isNotEmpty;
        final notesBonus =
            (solIntent && hasNotes) ? 0.08 : (hasNotes ? 0.03 : 0.0);
        final qualityScore = (r['quality_score'] as num?)?.toDouble() ?? 1.0;
        final qualityPenalty = qualityScore < 0.60 ? -0.35 : 0.0;
        final bm25Val = (r['rank'] as num?)?.toDouble() ?? 0.0;

        hits.add(LocalKbHit(
          id: (r['id'] as num?)?.toInt() ?? 0,
          subject: (r['subject'] ?? '').toString(),
          docType: (r['doc_type'] ?? 'book').toString(),
          pageNum: (r['page_num'] as num?)?.toInt() ?? 0,
          rawText: cleanDisplayText((r['raw_text'] ?? '').toString()),
          solutionNotes: solNotes,
          bm25: bm25Val,
          coverage: coverage,
          score: coverage + notesBonus + qualityPenalty,
          matchedKeywords: matched,
          totalKeywords: keywordVariants.length,
          qualityScore: qualityScore,
        ));
      }

      hits.sort((a, b) {
        final cmpScore = b.score.compareTo(a.score);
        if (cmpScore != 0) return cmpScore;
        return a.bm25.compareTo(b.bm25);
      });

      return hits.take(limit).toList();
    } catch (e, st) {
      AppLog.error('local_kb.search', e, st);
      return const [];
    }
  }

  Future<LocalKbResult> answer(
    String query, {
    String? subjectFilter,
  }) async {
    if (isOutOfScope(query)) {
      return LocalKbResult(
        mode: 'out_of_scope',
        answeredLocally: true,
        answer: _config['out_of_scope_reply'] ??
            'عذراً، أنا مخصص لمنهج السادس الإعدادي فقط.',
      );
    }

    if (!isSupported) {
      return const LocalKbResult(
        mode: 'gemini_fallback',
        answeredLocally: false,
      );
    }

    try {
      await _getDb();
    } catch (_) {
      return const LocalKbResult(
        mode: 'gemini_fallback',
        answeredLocally: false,
      );
    }

    if (isOutOfScope(query)) {
      return LocalKbResult(
        mode: 'out_of_scope',
        answeredLocally: true,
        answer: _config['out_of_scope_reply'] ??
            'عذراً، أنا مخصص لمنهج السادس الإعدادي فقط.',
      );
    }

    final intent = StudentIntentDetector.detect(query);
    final keywords = extractKeywords(query);
    final hits = await searchLocal(
      query,
      subjectFilter: subjectFilter,
      limit: 4,
    );

    // "وسّع/اختبرني" لا يلبيها المرجع المحلي: نكمل للذكاء لكن مع مقاطع الكتب كسياق.
    if (hits.isNotEmpty && !intent.needsOnline) {
      final top = hits.first;
      final isEnAcronym = keywords.length == 1 &&
          keywords.first.length >= 3 &&
          RegExp(r'^[a-z0-9]+$').hasMatch(keywords.first);
      final strongSingle = keywords.length == 1 &&
          (keywords.first.length >= 4 || isEnAcronym) &&
          top.matchedKeywords >= 1 &&
          top.coverage >= 1.0 &&
          top.qualityScore >= 0.70;
      final strongMulti =
          top.coverage >= 0.75 && top.matchedKeywords >= 2 && top.qualityScore >= 0.65;

      if (strongMulti || strongSingle) {
        final snippet = formatSnippetForIntent(top.rawText, keywords, intent);
        final label = formatSourceLabel(top.subject, top.docType);
        // طلب مثال ولا يوجد مثال في الصفحة → نترك الجواب للذكاء بدل عرض نص لا يلبي الطلب.
        if (snippet.trim().isEmpty) {
          return _fallbackResult(hits, keywords, intent);
        }
        final buf = StringBuffer(
          '${_leadFor(intent)} **$label** (صفحة ${top.pageNum}):\n\n$snippet',
        );

        var notesBlock = top.solutionNotes.trim();
        if (notesBlock.isEmpty) {
          for (final h in hits.skip(1)) {
            if (h.solutionNotes.trim().isNotEmpty && h.coverage >= 0.5) {
              notesBlock = h.solutionNotes.trim();
              break;
            }
          }
        }
        if (notesBlock.isNotEmpty) {
          buf.write('\n\n📌 تنبيه وزاري وملاحظات الحل:\n$notesBlock');
        }

        return LocalKbResult(
          mode: 'local_answer',
          answeredLocally: true,
          answer: buf.toString(),
          subject: top.subject,
          docType: top.docType,
          pageNum: top.pageNum,
          confidence: double.parse(top.coverage.toStringAsFixed(2)),
          solutionNotes: notesBlock,
          sources: hits,
          intent: intent,
        );
      }
    }

    return _fallbackResult(hits, keywords, intent);
  }

  LocalKbResult _fallbackResult(
    List<LocalKbHit> hits,
    List<String> keywords,
    StudentIntent intent,
  ) {
    final contextBlocks = <String>[];
    for (final h in hits) {
      final rawCut = extractRelevantAnswer(
        h.rawText,
        keywords,
        maxLength: 750,
      );
      final block = StringBuffer(
        '[${h.subject} - صفحة ${h.pageNum}]\n$rawCut',
      );
      if (h.hasSolutionNotes) {
        final notesCut = _truncateCleanly(h.solutionNotes, 420);
        block.write('\n[ملاحظات الحل]:\n$notesCut');
      }
      contextBlocks.add(block.toString());
    }

    return LocalKbResult(
      mode: 'gemini_fallback',
      answeredLocally: false,
      contextBlocks: contextBlocks,
      sources: hits,
      intent: intent,
    );
  }
}
