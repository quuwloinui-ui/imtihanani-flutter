import 'dart:convert';
import 'dart:math' as math;

import '../../core/constants/app_constants.dart';

const weekDays = [
  'السبت',
  'الأحد',
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
];
const studySubjects = AppConstants.iraqi6thSubjects;
int dayIndex(DateTime date) => (date.weekday + 1) % 7;
DateTime weekStart(DateTime date) =>
    DateTime(date.year, date.month, date.day - dayIndex(date));
String weekId(DateTime date) =>
    weekStart(date).toIso8601String().split('T').first;
String clockText(int minute) {
  final hour = minute ~/ 60 % 24;
  final suffix = hour < 12 ? 'ص' : 'م';
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h:${(minute % 60).toString().padLeft(2, '0')} $suffix';
}

String durationText(int minutes) {
  if (minutes < 60) return '$minutes د';
  final rest = minutes % 60;
  return '${minutes ~/ 60} س${rest == 0 ? '' : ' و$rest د'}';
}

class Lesson {
  const Lesson({
    required this.day,
    required this.start,
    required this.minutes,
    required this.subject,
    required this.topic,
    this.pause = 0,
    this.completedWeek = '',
  });
  final int day, start, minutes, pause;
  final String subject, topic, completedWeek;
  int get end => start + minutes;
  int get freeAt => end + pause;
  bool get valid =>
      day >= 0 &&
      day < 7 &&
      start >= 0 &&
      minutes >= 5 &&
      pause >= 0 &&
      freeAt <= 1440 &&
      studySubjects.contains(subject) &&
      topic.trim().isNotEmpty &&
      topic.length <= 180;
  bool clashes(Lesson other) =>
      day == other.day && start < other.freeAt && other.start < freeAt;
  bool done(DateTime now) => completedWeek == weekId(now);
  Lesson toggle(DateTime now) => Lesson(
    day: day,
    start: start,
    minutes: minutes,
    pause: pause,
    subject: subject,
    topic: topic,
    completedWeek: done(now) ? '' : weekId(now),
  );
  Map<String, dynamic> get slot => {
    'day': weekDays[day],
    'start': start,
    'minutes': minutes,
    'pause': pause,
    'subject': subject,
  };
  Map<String, dynamic> toJson() => {
    ...slot,
    'topic': topic,
    'done': completedWeek,
  };
  factory Lesson.read(Map raw) {
    final lesson = Lesson(
      day: weekDays.indexOf(raw['day'] as String),
      start: raw['start'] as int,
      minutes: raw['minutes'] as int,
      pause: raw['pause'] as int,
      subject: raw['subject'] as String,
      topic: raw['topic'] as String,
      completedWeek: raw['done'] as String? ?? '',
    );
    if (!lesson.valid) throw const FormatException('Invalid lesson');
    return lesson;
  }
}

class StudyWeek {
  StudyWeek(Iterable<Lesson> items, {this.advice = ''})
    : lessons = List.unmodifiable(
        items.toList()..sort(
          (a, b) => a.day == b.day
              ? a.start.compareTo(b.start)
              : a.day.compareTo(b.day),
        ),
      ) {
    Lesson? prev;
    for (final lesson in lessons) {
      if (!lesson.valid || (prev != null && prev.clashes(lesson))) {
        throw const FormatException('Invalid timetable');
      }
      prev = lesson;
    }
  }
  final List<Lesson> lessons;
  final String advice;
  List<Lesson> on(int day) => lessons.where((l) => l.day == day).toList();
  int get minutes => lessons.fold(0, (total, l) => total + l.minutes);
  StudyWeek replace(Lesson lesson, [Lesson? changed]) => StudyWeek([
    for (final item in lessons)
      if (item != lesson) item,
    if (changed != null) changed,
  ], advice: advice);
  String encode() => jsonEncode({'lessons': lessons, 'advice': advice});
  factory StudyWeek.decode(String raw) {
    final data = jsonDecode(raw) as Map;
    return StudyWeek(
      (data['lessons'] as List).cast<Map>().map(Lesson.read),
      advice: data['advice'] as String? ?? '',
    );
  }
  String asText() {
    final out = StringBuffer('جدولي الأسبوعي • امتحاناتي\n');
    for (int day = 0; day < 7; day++) {
      final rows = on(day);
      out.writeln('\n${weekDays[day]}${rows.isEmpty ? ' • راحة' : ''}');
      for (final l in rows) {
        out.writeln(
          '${clockText(l.start)} – ${clockText(l.end)} • ${l.subject} • ${l.topic}',
        );
        if (l.pause > 0) out.writeln('استراحة ${l.pause} د');
      }
    }
    return out.toString().trim();
  }
}

/// A suggested week contains only new slots. Times and breaks stay under
/// device control, even when the online service chooses study topics.
class WeekBuilder {
  WeekBuilder({
    required this.days,
    required this.subjects,
    required this.start,
    required this.end,
    required this.focus,
    required this.pause,
    this.priority,
  });
  final Set<int> days;
  final List<String> subjects;
  final int start, end, focus, pause;
  final String? priority;

  List<Lesson> generate(StudyWeek existing) {
    if (days.isEmpty ||
        subjects.isEmpty ||
        start < 0 ||
        end > 1440 ||
        focus < 15 ||
        focus > 180 ||
        pause < 0 ||
        pause > 60 ||
        end - start < focus) {
      return [];
    }
    final chosen = subjects.toSet().where(studySubjects.contains).toList();
    if (chosen.isEmpty) return [];
    final order = [
      if (chosen.contains(priority)) priority!,
      ...chosen.where((s) => s != priority),
    ];
    final wheel = [...order];
    if (chosen.length > 1 && chosen.contains(priority)) {
      wheel.insert(math.max(2, (chosen.length + 1) ~/ 2), priority!);
    }
    const tasks = {
      'التربية الإسلامية': [
        'اقرأ المقطع المقرر واشرح معاني المفردات',
        'سمّع الآيات من الذاكرة وصحّح مواضع التوقف',
        'حلّ أسئلة الأحكام وراجع الدليل لكل إجابة',
      ],
      'اللغة العربية': [
        'لخّص قاعدة الدرس مع مثالين من عندك',
        'طبّق القاعدة على أسئلة وزارية وأعرب الشواهد',
        'سمّع النص الأدبي ثم راجع الأسئلة عن الشاعر',
      ],
      'اللغة الإنكليزية': [
        'راجع مفردات الوحدة واكتب جملاً قصيرة بها',
        'طبّق قاعدة الوحدة على تمارين الكتاب',
        'اقرأ قطعة وأجب عن أسئلتها دون ترجمة مسبقة',
      ],
      'الرياضيات': [
        'راجع طريقة الحل ثم أعد حلّ مثال دون النظر للخطوات',
        'حلّ مسائل متدرجة وسجّل الخطوة الأصعب',
        'جرّب سؤالاً وزارياً بوقت محدّد ودقّق الناتج',
      ],
      'الفيزياء': [
        'اكتب قوانين الفصل ومعنى كل رمز ووحدته',
        'حلّ مسائل الفصل بعد تحويل الوحدات',
        'فسّر ظواهر الدرس وراجع تعاليل الوزاري',
      ],
      'الكيمياء': [
        'راجع مفاهيم الفصل ورتّب القوانين في ورقة واحدة',
        'تدرّب على المعادلات أو مسائل الفصل',
        'حلّ سؤالاً وزارياً وراجع الأخطاء الحسابية',
      ],
      'الأحياء': [
        'ارسم مخطّط الدرس وسمِّ الأجزاء من الذاكرة',
        'راجع التعاريف وقارن بين المفاهيم المتشابهة',
        'حلّ أسئلة التعاليل والرسوم ثم دقّق الأجوبة',
      ],
    };
    const review = 'أعد حلّ الأسئلة التي أخطأت فيها دون الرجوع للجواب';
    final seen = <String, int>{};
    final out = <Lesson>[];
    for (final day in days.toList()..sort()) {
      if (day < 0 || day >= 7) continue;
      int cursor = start, count = 0;
      final busy = existing.on(day);
      void fillUntil(int limit, {bool beforeFixed = false}) {
        while (cursor + focus <= limit && count < 10) {
          final subject = out.length < order.length
              ? order[out.length]
              : wheel[(out.length - order.length) % wheel.length];
          final n = seen[subject] ?? 0;
          seen[subject] = n + 1;
          final hasNext = cursor + 2 * focus + pause <= limit && count < 9;
          out.add(
            Lesson(
              day: day,
              start: cursor,
              minutes: focus,
              pause: hasNext || beforeFixed ? pause : 0,
              subject: subject,
              topic: n % 4 == 3 ? review : tasks[subject]![n % 4],
            ),
          );
          cursor += focus + pause;
          count++;
        }
      }

      for (final fixed in busy) {
        if (fixed.freeAt <= start || fixed.start >= end) continue;
        fillUntil(math.min(end, fixed.start - pause), beforeFixed: true);
        cursor = math.max(cursor, math.max(fixed.freeAt, fixed.end + pause));
      }
      fillUntil(end);
    }
    return out;
  }
}

/// The server can reorder subjects and supply tasks, but cannot move or
/// duplicate a session, or change the number of lessons per subject.
StudyWeek? onlineSuggestion(List<Lesson> slots, Map<String, dynamic> response) {
  if (response['source'] != 'ai' ||
      response['days'] is! List ||
      slots.isEmpty) {
    return null;
  }
  final available = <String, int>{};
  for (final l in slots) {
    available[l.subject] = (available[l.subject] ?? 0) + 1;
  }
  final result = <Lesson>[];
  for (final day in response['days'] as List) {
    if (day is! Map || day['blocks'] is! List) return null;
    for (final b in day['blocks'] as List) {
      if (result.length >= slots.length || b is! Map) return null;
      final slot = slots[result.length];
      final sub = b['subject'], topic = b['topic'];
      if (day['day'] != weekDays[slot.day] ||
          b['start'] != slot.start ||
          b['minutes'] != slot.minutes ||
          b['pause'] != slot.pause ||
          sub is! String ||
          (available[sub] ?? 0) < 1 ||
          topic is! String ||
          topic.trim().isEmpty ||
          topic.length > 180) {
        return null;
      }
      available[sub] = available[sub]! - 1;
      result.add(
        Lesson(
          day: slot.day,
          start: slot.start,
          minutes: slot.minutes,
          pause: slot.pause,
          subject: sub,
          topic: topic.trim(),
        ),
      );
    }
  }
  if (result.length != slots.length) return null;
  final tip = response['advice'];
  return StudyWeek(
    result,
    advice: tip is String && tip.length <= 400 ? tip.trim() : '',
  );
}
