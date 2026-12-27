import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/storage/prefs_storage.dart';
import '../core/utils/app_log.dart';
import '../models/dream_radar_model.dart';
import '../models/exam_model.dart';
import '../models/submission_model.dart';

class DreamRadarProvider extends ChangeNotifier {
  static const Map<String, List<String>> _subjectKeywords = {
    'التربية الإسلامية': ['اسلامية', 'إسلامية', 'الاسلامية', 'الإسلامية'],
    'اللغة العربية': [
      'عربي',
      'العربي',
      'عربية',
      'العربية',
      'قواعد',
      'ادب',
      'أدب',
    ],
    'اللغة الإنكليزية': ['انكليزي', 'إنكليزي', 'انجليزي', 'إنجليزي', 'english'],
    'الرياضيات': ['رياضيات', 'الرياضيات'],
    'الفيزياء': ['فيزياء', 'الفيزياء'],
    'الكيمياء': ['كيمياء', 'الكيمياء'],
    'الأحياء': ['احياء', 'أحياء', 'الاحياء', 'الأحياء'],
  };

  static const Map<String, Map<String, String>> _subjectMinisterialFocus = {
    'الفيزياء': {
      'chapter': 'الفصل الأول (المتسعات) والثاني (الحث الكهرومغناطيسي)',
      'tip': 'تشكّل مسائل المتسعات وقانون لنز والملفات أكثر من 35% من الدرجة الوزارية.',
    },
    'الكيمياء': {
      'chapter': 'الثرموداينمك والاتزان الكيميائي والأيوني',
      'tip': 'ركّز على تعاليل علاقة كبس ومسائل بفر وقاعدة لوشاتليه لثبات الدرجة الكاملة.',
    },
    'الأحياء': {
      'chapter': 'الفصل الأول (الخلية) والثالث (التكاثر)',
      'tip': 'الرسومات الوزارية والمقارنات في الأنسجة والتكاثر تضمن لك +20 درجة سريعة.',
    },
    'الرياضيات': {
      'chapter': 'الأعداد المركبة (ديموافر) والتكامل والتفاضل',
      'tip': 'مراجعة خطوات ديموافر وتطبيقات النهايات العظمى تمنع خسارة درجات الخطوات.',
    },
    'اللغة العربية': {
      'chapter': 'أسلوبا الاستفهام والنفي والتقديم والتأخير',
      'tip': 'حفظ شروط الإعراب مع الأمثلة القرآنية والشعرية الوزارية يرفع درجتك مباشرة.',
    },
    'اللغة الإنكليزية': {
      'chapter': 'الإنشاءات الوزارية + قواعد الوحدات 1 و 2 و 3',
      'tip': 'الإنشاءات وحدها تساوي 20 درجة؛ إتقانها يرفع معدلك العام بسرعة.',
    },
    'التربية الإسلامية': {
      'chapter': 'أحكام التلاوة والسور المقررة والأحاديث',
      'tip': 'مادة ذهبية لرفع المعدل إلى 98+ بأقل جهد مقارنة بالمواد العلمية.',
    },
  };

  static const String pendingProfessionKey = 'dream_v1_pending_profession';

  bool _disposed = false;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  String _userCode = 'guest';
  String _collegeId = 'med_mosul';
  String _professionId = 'prof_doctor';
  double? _customTarget;
  final Map<String, double> _manualOverrides = {};
  final Set<String> _completedTasks = {};
  final Map<String, List<double>> _examScoresBySubject = {};
  bool _loaded = false;

  String get collegeId => _collegeId;
  String get professionId => _professionId;
  double? get customTarget => _customTarget;
  bool get hasManualOverrides => _manualOverrides.isNotEmpty;

  DreamProfession get selectedProfession {
    return kIraqiDreamProfessions.firstWhere(
      (p) => p.id == _professionId,
      orElse: () => kIraqiDreamProfessions.first,
    );
  }

  String formatDisplayName(String rawName) =>
      selectedProfession.formatName(rawName);

  DreamCollege get selectedCollege {
    return kIraqiDreamColleges.firstWhere(
      (c) => c.id == _collegeId,
      orElse: () => kIraqiDreamColleges.first,
    );
  }

  double get targetAverage => _customTarget ?? selectedCollege.cutoff;

  String _key(String suffix) => 'dream_v1_${_userCode}_$suffix';

  Future<void> ensureLoaded(String userCode) async {
    final normalized = userCode.trim().isEmpty ? 'guest' : userCode.trim();
    if (_loaded && _userCode == normalized) return;
    if (_userCode != normalized) {
      _professionId = 'prof_doctor';
      _collegeId = 'med_mosul';
      _customTarget = null;
      _examScoresBySubject.clear();
      _manualOverrides.clear();
      _completedTasks.clear();
    }
    _userCode = normalized;
    _loaded = true;

    final savedProf = PrefsStorage.getString(_key('profession'));
    final pendingProf = PrefsStorage.getString(pendingProfessionKey);
    if (pendingProf.isNotEmpty) {
      _professionId = pendingProf;
      await PrefsStorage.setString(_key('profession'), pendingProf);
      await PrefsStorage.setString(pendingProfessionKey, '');
      if (_disposed || _userCode != normalized) return;
      final linked = selectedProfession.linkedCollegeId;
      if (PrefsStorage.getString(_key('college')).isEmpty) {
        _collegeId = linked;
        await PrefsStorage.setString(_key('college'), linked);
      }
    } else if (savedProf.isNotEmpty) {
      _professionId = savedProf;
    }

    if (_disposed || _userCode != normalized) return;
    final savedCollege = PrefsStorage.getString(_key('college'));
    if (savedCollege.isNotEmpty) {
      _collegeId = savedCollege;
    }

    final savedCustom = PrefsStorage.getString(_key('custom_target'));
    _customTarget = savedCustom.isNotEmpty
        ? double.tryParse(savedCustom)
        : null;

    _manualOverrides.clear();
    final rawOverrides = PrefsStorage.getString(_key('overrides'));
    if (rawOverrides.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawOverrides);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            if (v is num) {
              _manualOverrides[k.toString()] = v.toDouble().clamp(0.0, 100.0);
            }
          });
        }
      } catch (e, st) {
        AppLog.error('dream_radar_overrides', e, st);
      }
    }

    _completedTasks.clear();
    final rawTasks = PrefsStorage.getString(_key('tasks'));
    if (rawTasks.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawTasks);
        if (decoded is List) {
          _completedTasks.addAll(decoded.whereType<String>());
        }
      } catch (e, st) {
        AppLog.error('dream_radar_tasks', e, st);
      }
    }

    _notify();
  }

  void syncFromExams(List<ExamModel> exams, Map<String, SubmissionModel> mine) {
    final nextMap = <String, List<double>>{};
    for (final exam in exams) {
      final sub = mine[exam.id];
      if (sub == null || !sub.graded || exam.maxScore <= 0) continue;
      final subject = matchSubject(exam.title);
      if (subject == null) continue;
      final pct = ((sub.total / exam.maxScore) * 100.0).clamp(0.0, 100.0);
      nextMap.putIfAbsent(subject, () => []).add(pct);
    }

    final changed =
        nextMap.length != _examScoresBySubject.length ||
        nextMap.entries.any(
          (entry) => !listEquals(entry.value, _examScoresBySubject[entry.key]),
        );
    if (changed) {
      _examScoresBySubject
        ..clear()
        ..addAll(nextMap);
      _notify();
    }
  }

  static String? matchSubject(String title) {
    final lower = title.toLowerCase();
    for (final entry in _subjectKeywords.entries) {
      for (final kw in entry.value) {
        if (lower.contains(kw)) return entry.key;
      }
    }
    return null;
  }

  List<SubjectRadarEntry> get subjectEntries {
    return AppConstants.iraqi6thSubjects.map((subject) {
      final manual = _manualOverrides[subject];
      final examList = _examScoresBySubject[subject] ?? const [];
      if (manual != null) {
        return SubjectRadarEntry(
          subject: subject,
          score: manual,
          source: SubjectScoreSource.manual,
          examCount: examList.length,
        );
      }
      if (examList.isNotEmpty) {
        final avg = examList.reduce((a, b) => a + b) / examList.length;
        return SubjectRadarEntry(
          subject: subject,
          score: avg,
          source: SubjectScoreSource.exam,
          examCount: examList.length,
        );
      }
      return SubjectRadarEntry(
        subject: subject,
        score: 85.0,
        source: SubjectScoreSource.baseline,
        examCount: 0,
      );
    }).toList();
  }

  int get realGradedSubjectCount => _examScoresBySubject.length;

  double get predictedAverage {
    final list = subjectEntries;
    if (list.isEmpty) return 0;
    final sum = list.fold<double>(0, (acc, e) => acc + e.score);
    return sum / list.length;
  }

  double get gapToTarget => targetAverage - predictedAverage;

  double get readinessPercent {
    if (targetAverage <= 0) return 0;
    return ((predictedAverage / targetAverage) * 100.0).clamp(0.0, 100.0);
  }

  bool get isQualified => predictedAverage >= targetAverage;

  List<LostMarksDiagnostic> get lostMarksDiagnostics {
    final entries = [...subjectEntries]
      ..sort((a, b) => a.score.compareTo(b.score));
    final count = AppConstants.iraqi6thSubjects.length;
    final target = targetAverage;

    final out = <LostMarksDiagnostic>[];
    for (final entry in entries) {
      final deficit = (target - entry.score).clamp(0.0, 100.0);
      if (deficit <= 0.3 && out.isNotEmpty) continue;
      final impact = deficit / count;
      final focus =
          _subjectMinisterialFocus[entry.subject] ??
          const {
            'chapter': 'الفصول الأساسية في المنهج الوزاري',
            'tip': 'ركّز على الأسئلة الوزارية المكررة في الملازم.',
          };
      out.add(
        LostMarksDiagnostic(
          subject: entry.subject,
          currentScore: entry.score,
          targetScore: target,
          averageImpact: impact,
          keyChapter: focus['chapter'] ?? '',
          tip: focus['tip'] ?? '',
        ),
      );
      if (out.length >= 3) break;
    }
    return out;
  }

  List<WeeklyGapTask> get weeklyTasks {
    final diags = lostMarksDiagnostics;
    final tasks = <WeeklyGapTask>[];
    for (final d in diags) {
      final id = 'gap_${d.subject}';
      final gain = (d.averageImpact > 0.2 ? d.averageImpact : 0.5)
          .toStringAsFixed(1);
      tasks.add(
        WeeklyGapTask(
          id: id,
          subject: d.subject,
          title: 'مراجعة ${d.keyChapter} وحل 5 أسئلة وزارية',
          gainHint: '+$gain% للمعدل',
          done: _completedTasks.contains(id),
        ),
      );
    }
    const selfTestId = 'gap_online_quiz';
    tasks.add(
      WeeklyGapTask(
        id: selfTestId,
        subject: 'تحدي أسبوعي',
        title: 'إكمال امتحان أو مسابقة أونلاين واحدة بدقة 90%+',
        gainHint: 'تثبيت المستوى',
        done: _completedTasks.contains(selfTestId),
      ),
    );
    return tasks;
  }

  Future<void> selectProfession(String id, {bool syncCollege = true}) async {
    final owner = _userCode;
    _professionId = id;
    await PrefsStorage.setString(_key('profession'), id);
    if (_disposed || owner != _userCode) return;
    if (syncCollege) {
      final linked = selectedProfession.linkedCollegeId;
      _collegeId = linked;
      _customTarget = null;
      await PrefsStorage.setString(_key('college'), linked);
      if (_disposed || owner != _userCode) return;
      await PrefsStorage.setString(_key('custom_target'), '');
    }
    _notify();
  }

  Future<void> selectCollege(String id) async {
    final owner = _userCode;
    _collegeId = id;
    _customTarget = null;
    await PrefsStorage.setString(_key('college'), id);
    if (_disposed || owner != _userCode) return;
    await PrefsStorage.setString(_key('custom_target'), '');
    _notify();
  }

  Future<void> setCustomTarget(double target) async {
    final clamped = target.clamp(50.0, 100.0);
    _customTarget = clamped;
    await PrefsStorage.setString(
      _key('custom_target'),
      clamped.toStringAsFixed(1),
    );
    _notify();
  }

  Future<void> setSubjectScore(String subject, double score) async {
    _manualOverrides[subject] = score.clamp(0.0, 100.0);
    await PrefsStorage.setString(
      _key('overrides'),
      jsonEncode(_manualOverrides),
    );
    _notify();
  }

  Future<void> resetOverridesToRealExams() async {
    _manualOverrides.clear();
    await PrefsStorage.setString(_key('overrides'), '');
    _notify();
  }

  Future<void> toggleTask(String taskId) async {
    if (_completedTasks.contains(taskId)) {
      _completedTasks.remove(taskId);
    } else {
      _completedTasks.add(taskId);
    }
    await PrefsStorage.setString(
      _key('tasks'),
      jsonEncode(_completedTasks.toList()),
    );
    _notify();
  }
}
