import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/theme/theme_provider.dart';
import '../../repositories/quiz_repository.dart';

class MillionScreen extends StatefulWidget {
  const MillionScreen({super.key});
  @override
  State<MillionScreen> createState() => _MillionScreenState();
}

class _MillionScreenState extends State<MillionScreen> {
  final _repo = QuizRepository.instance;
  String? _subject, _chapter, _topic;
  List _subjects = [], _chapters = [], _topics = [];
  Map<String, dynamic>? _g;
  int _options = 4;
  bool _busy = false;
  dynamic _c; // ألوان التطبيق، تُحدَّث في build

  @override
  void initState() {
    super.initState();
    _run(() async => _subjects = await _repo.millionMeta());
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      _say(e.toString());
    }
    if (mounted) setState(() => _busy = false);
  }

  void _say(String text) {
    if (!mounted) return;
    showDialog(context: context, builder: (_) => AlertDialog(content: Text(text)));
  }

  Widget _card(Widget child, {Color? color, Color? border}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: color ?? _c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: border ?? _c.border)),
        child: child,
      );

  Widget _pick(String label, IconData icon, List items, String? value, ValueChanged<String?> on) =>
      DropdownButtonFormField<String>(
        key: ValueKey('$label${items.length}$value'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)))),
        items: [
          const DropdownMenuItem<String>(child: Text('الكل')),
          for (final i in items) DropdownMenuItem<String>(value: i['name'], child: Text('${i['name']} (${i['n']})', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: on,
      );

  Future<void> _answer(int i) => _run(() async {
        final r = await _repo.million('answer', {'id': _g!['id'], 'choice': i});
        _g = r;
        final ok = r['correct'] == true;
        if (r['done'] == true) {
          _say(r['level'] == 15 ? 'مبروك! وصلت إلى المليون 🏆' : 'إجابة خاطئة. رصيدك ${r['won']}');
        } else if (ok) {
          _say('إجابة صحيحة ✅');
        }
      });

  Future<void> _help(String type) => _run(() async {
        final r = await _repo.million('lifeline', {'id': _g!['id'], 'type': type});
        _g = r;
        if (r['friend'] != null) _say('📞 ${r['friend']}');
        if (r['votes'] != null) {
          final v = r['votes'] as List;
          _say('👥 تصويت الجمهور\n${[for (var i = 0; i < v.length; i++) if (v[i] > 0) '${r['question']['opts'][i]}: ${v[i]}%'].join('\n')}');
        }
      });

  Future<void> _leaders() => _run(() async {
        final rows = (await _repo.millionLeaders()) as List;
        if (!mounted) return;
        showModalBottomSheet(
          context: context,
          builder: (_) => rows.isEmpty
              ? const SizedBox(height: 160, child: Center(child: Text('لم يصل أحد إلى المليون بعد')))
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => ListTile(
                    tileColor: i == 0 ? _c.goldSoft : _c.surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: _c.border)),
                    leading: Text(i < 3 ? const ['🥇', '🥈', '🥉'][i] : '${i + 1}', style: const TextStyle(fontSize: 22)),
                    title: Text('${rows[i]['name']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${rows[i]['subject']}'),
                    trailing: Text('${rows[i]['wins']}× · ${rows[i]['secs']} ث'),
                  ),
                ),
        );
      });

  List<Widget> _setup() => [
        _card(Column(children: [
          _pick('المادة', Icons.menu_book, _subjects, _subject, (v) => _run(() async {
                _subject = v;
                _chapter = _topic = null;
                _topics = [];
                _chapters = v == null ? [] : await _repo.millionMeta(v);
              })),
          const SizedBox(height: 12),
          _pick('الفصل', Icons.bookmarks_outlined, _chapters, _chapter, (v) => _run(() async {
                _chapter = v;
                _topic = null;
                _topics = v == null ? [] : await _repo.millionMeta(_subject, v);
              })),
          const SizedBox(height: 12),
          _pick('الموضوع', Icons.topic_outlined, _topics, _topic, (v) => setState(() => _topic = v)),
        ])),
        const SizedBox(height: 12),
        _card(Row(children: [
          const Icon(Icons.checklist),
          const SizedBox(width: 8),
          const Expanded(child: Text('عدد الخيارات')),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: 4, label: Text('4')), ButtonSegment(value: 5, label: Text('5'))],
            selected: {_options},
            onSelectionChanged: (v) => setState(() => _options = v.first),
          ),
        ])),
        const SizedBox(height: 16),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: _subject == null ? null : () => _run(() async => _g = await _repo.million('start', {'subject': _subject, 'chapter': _chapter, 'topic': _topic, 'options': _options})),
            icon: const Icon(Icons.play_arrow),
            label: const Text('ابدأ اللعب'),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _leaders, icon: const Icon(Icons.leaderboard), label: const Text('لوحة الصدارة')),
      ];

  Widget _lifeline(String type, IconData icon, String label, bool used) => Expanded(
        child: Opacity(
          opacity: used ? .35 : 1,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: used || _busy ? null : () => _help(type),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(color: _c.primarySoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: _c.border)),
              child: Column(children: [Icon(icon, color: _c.primary), const SizedBox(height: 4), Text(label, style: const TextStyle(fontSize: 12))]),
            ),
          ),
        ),
      );

  Widget _option(int i, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _busy ? null : () => _answer(i),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _c.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _c.border)),
            child: Row(children: [
              CircleAvatar(radius: 15, backgroundColor: _c.primarySoft, child: Text(const ['أ', 'ب', 'ج', 'د', 'هـ'][i], style: TextStyle(color: _c.primary, fontWeight: FontWeight.bold))),
              const SizedBox(width: 12),
              Expanded(child: Text(text)),
            ]),
          ),
        ),
      );

  Widget _ladder(List prizes, int level) => _card(Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          leading: const Icon(Icons.stairs),
          title: const Text('سلم الجوائز'),
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = prizes.length - 1; i >= 0; i--)
                Chip(
                  avatar: i < level ? Icon(Icons.check_circle, size: 16, color: _c.ok) : (i == 4 || i == 9) ? const Icon(Icons.lock, size: 14) : null,
                  label: Text('${i + 1} · ${prizes[i]}'),
                  backgroundColor: i == level ? _c.goldSoft : null,
                  side: BorderSide(color: i == level ? _c.gold : _c.border),
                ),
            ]),
          ],
        ),
      ));

  List<Widget> _game() {
    final g = _g!, q = g['question'], used = g['used'] as List, level = g['level'] as int, prizes = g['prizes'] as List;
    if (q == null) {
      final win = level == 15;
      return [
        _card(
          Column(children: [
            Icon(win ? Icons.emoji_events : Icons.flag, size: 56, color: _c.gold),
            const SizedBox(height: 8),
            Text(win ? 'مبروك! وصلت إلى المليون' : 'انتهت اللعبة', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('رصيدك: ${g['won']}'),
          ]),
          color: _c.goldSoft,
          border: _c.gold,
        ),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: () => setState(() => _g = null), icon: const Icon(Icons.replay), label: const Text('لعبة جديدة')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _leaders, icon: const Icon(Icons.leaderboard), label: const Text('لوحة الصدارة')),
        const SizedBox(height: 12),
        _ladder(prizes, level),
      ];
    }
    return [
      _card(Column(children: [
        Row(children: [
          Text('السؤال ${level + 1} / 15', style: const TextStyle(fontWeight: FontWeight.bold)),
          const Spacer(),
          Chip(avatar: Icon(Icons.savings, size: 16, color: _c.gold), label: Text('رصيدك ${level == 0 ? 0 : prizes[level - 1]}'), backgroundColor: _c.goldSoft),
        ]),
        LinearProgressIndicator(value: level / 15, minHeight: 8, borderRadius: BorderRadius.circular(8)),
      ])),
      const SizedBox(height: 10),
      Row(children: [
        _lifeline('fifty', Icons.remove_circle_outline, 'حذف إجابتين', used.contains('fifty')),
        const SizedBox(width: 8),
        _lifeline('audience', Icons.groups, 'الجمهور', used.contains('audience')),
        const SizedBox(width: 8),
        _lifeline('friend', Icons.phone_in_talk, 'صديق', used.contains('friend')),
      ]),
      const SizedBox(height: 10),
      _card(Text(q['t'], textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium), border: _c.primary),
      const SizedBox(height: 12),
      for (var i = 0; i < (q['opts'] as List).length; i++)
        if (!(q['hidden'] as List).contains(i)) _option(i, q['opts'][i]),
      TextButton.icon(onPressed: () => _run(() async => _g = await _repo.million('quit', {'id': g['id']})), icon: const Icon(Icons.logout), label: const Text('انسحاب بالرصيد الحالي')),
      _ladder(prizes, level),
    ];
  }

  @override
  Widget build(BuildContext context) {
    _c = context.watch<ThemeProvider>().colors(context);
    return Scaffold(
      backgroundColor: _c.bg,
      appBar: AppBar(title: const Text('طريق المليون'), actions: [IconButton(tooltip: 'لوحة الصدارة', onPressed: _leaders, icon: const Icon(Icons.leaderboard))]),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (_busy) const LinearProgressIndicator(),
          ...(_g == null ? _setup() : _game()),
        ]),
      ),
    );
  }
}
