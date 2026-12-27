import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../repositories/quiz_repository.dart';
import '../../../core/constants/app_constants.dart';
import 'tribe_art.dart';
import 'tribe_quiz.dart';

class TribeEntry extends StatelessWidget {
  const TribeEntry({super.key});
  @override
  Widget build(BuildContext context) => Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: const Color(0xff103e3b),
      child: ListTile(
          contentPadding: const EdgeInsets.all(14),
          leading: const TribeArt(0, size: 54),
          title: const Text('حرب القبائل',
              style:
                  TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          subtitle: const Text('اختر قبيلتك ونافس بساعات الدراسة والأسئلة',
              style: TextStyle(color: Color(0xffc9eee2))),
          trailing: const Icon(Icons.arrow_forward_ios,
              color: Colors.white, size: 16),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const TribeScreen()))));
}

class TribeScreen extends StatefulWidget {
  const TribeScreen({super.key});
  @override
  State<TribeScreen> createState() => _TribeScreenState();
}

class _TribeScreenState extends State<TribeScreen> {
  final api = QuizRepository.instance.api;
  final query = TextEditingController();
  static const notices = [
    'لا يوجد إعلان',
    'لنرفع ساعات الدراسة هذا الأسبوع',
    'بطولة الأسئلة مفتوحة، شارك الآن',
    'راجعوا المنهج قبل التحدي',
    'أحسنتم يا أبطال، واصلوا التقدّم'
  ];
  static const roles = {
    'leader': 'القائد',
    'deputy': 'نائب القائد',
    'member': 'عضو'
  };
  Map home = {};
  Map? get team => home['tribe'];
  bool get leader => home['role'] == 'leader';
  bool get manager => leader || home['role'] == 'deputy';
  List items = [];
  String tab = 'home', cursor = '';
  bool busy = false, loaded = false;
  String? error;
  Timer? ticker;
  @override
  void initState() {
    super.initState();
    load();
    ticker = Timer.periodic(const Duration(seconds: 65), (_) {
      if (mounted &&
          !busy &&
          ModalRoute.of(context)?.isCurrent == true &&
          (['home', 'ranking'].contains(tab) ||
              home['pending'] != null && tab == 'search')) {
        load();
      }
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    query.dispose();
    super.dispose();
  }

  void say(Object message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text('$message')));
  Future<void> load({String? page, bool more = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      if (page != null && page != tab) {
        items = [];
        cursor = '';
        tab = page;
      }
    });
    try {
      if (tab == 'home' || !loaded || (team == null && tab == 'search')) {
        final joining = team == null;
        home = await api.get('tribe/home');
        if (!mounted) return;
        loaded = true;
        if (team == null) {
          tab = 'search';
        } else if (joining) {
          tab = 'home';
        }
      }
      if (tab != 'home') {
        final path = switch (tab) {
          'search' => 'search?q=${Uri.encodeQueryComponent(query.text.trim())}',
          'ranking' => 'ranking',
          _ => '$tab?after=${more ? Uri.encodeQueryComponent(cursor) : ''}'
        };
        final data = await api.get('tribe/$path');
        if (!mounted) return;
        items = [if (more) ...items, ...(data['items'] ?? data['rows'] ?? [])];
        cursor = data['next'] ?? '';
      }
    } catch (e) {
      error = '$e';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> change(String action,
      [Map<String, dynamic> fields = const {}]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await api.post('tribe/$action', fields);
      if (!mounted) return;
      final page =
          ['approve', 'reject', 'kick', 'promote', 'demote'].contains(action)
              ? tab
              : 'home';
      busy = false;
      await load(page: page);
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        say(e);
      }
    }
  }

  Future<bool> confirm(String title) async =>
      await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(title: Text(title), actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('تراجع')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('تأكيد'))
              ])) ??
      false;
  Future<void> edit(String action) async {
    final create = action == 'create', member = action == 'avatar';
    int avatar = create
        ? 0
        : member
            ? home['avatar']
            : team!['avatar'];
    int notice = team?['notice'] ?? 0;
    String first = 'صقور', last = 'الرافدين';
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                    title: Text(create
                        ? 'تأسيس قبيلة'
                        : member
                            ? 'صورتي في القبيلة'
                            : 'شعار القبيلة والإعلان'),
                    content: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      if (create) ...[
                        DropdownButton<String>(
                            isExpanded: true,
                            value: first,
                            items: [
                              for (final x in [
                                'صقور',
                                'أسود',
                                'أبطال',
                                'نسور',
                                'أطباء',
                                'نجوم'
                              ])
                                DropdownMenuItem(value: x, child: Text(x))
                            ],
                            onChanged: (v) => update(() => first = v!)),
                        DropdownButton<String>(
                            isExpanded: true,
                            value: last,
                            items: [
                              for (final x in [
                                'الرافدين',
                                'العراق',
                                ...AppConstants.iraqiGovernorates
                              ])
                                DropdownMenuItem(value: x, child: Text(x))
                            ],
                            onChanged: (v) => update(() => last = v!)),
                        Text('$first $last',
                            style: Theme.of(ctx).textTheme.titleMedium)
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                          spacing: 4,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            for (int i = 0; i < 8; i++)
                              InkWell(
                                  onTap: () => update(() => avatar = i),
                                  child: Container(
                                      padding: const EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                              width: 2,
                                              color: i == avatar
                                                  ? Theme.of(ctx)
                                                      .colorScheme
                                                      .primary
                                                  : Colors.transparent)),
                                      child: TribeArt(i,
                                          member: member, size: 42)))
                          ]),
                      if (action == 'settings')
                        DropdownButton<int>(
                            isExpanded: true,
                            value: notice,
                            itemHeight: null,
                            items: [
                              for (int i = 0; i < notices.length; i++)
                                DropdownMenuItem(
                                    value: i,
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 10),
                                        child: Text(notices[i])))
                            ],
                            onChanged: (v) => update(() => notice = v!))
                    ])),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('تراجع')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text(create ? 'تأسيس' : 'حفظ'))
                    ])));
    if (ok == true && mounted) {
      await change(action, {
        'avatar': avatar,
        if (create) 'title': '$first $last',
        if (action == 'settings') 'notice': notice
      });
    }
  }

  String time(int seconds) =>
      '${seconds ~/ 3600} س ${seconds % 3600 ~/ 60} د ${seconds % 60} ث';
  Widget standing(Map m, int index) {
    final rank = tab == 'ranking';
    return Card(
        child: ListTile(
            leading: TribeArt(m['avatar']),
            title: Text("${rank ? '#${index + 1}  ' : ''}${m['name']}"),
            subtitle: Text(rank
                ? time(m['seconds'])
                : "${m['count']} / 500  •  ${m['id']}"),
            trailing: !rank && team == null && home['pending'] == null
                ? TextButton(
                    onPressed: m['count'] >= 500
                        ? null
                        : () async {
                            if (await confirm(
                                    "طلب الانضمام إلى ${m['name']}؟") &&
                                mounted) {
                              await change('join', {'id': m['id']});
                            }
                          },
                    child: Text(m['count'] >= 500 ? 'مكتملة' : 'انضمام'))
                : null));
  }

  Widget person(Map m) {
    final mine = m['code'] == home['code'], request = tab == 'requests';
    final editable = !mine &&
        manager &&
        m['role'] != 'leader' &&
        (leader || m['role'] == 'member');
    return Card(
        child: ListTile(
            leading: TribeArt(m['avatar'], member: true),
            title: Text(m['name']),
            subtitle: Text(request ? 'طلب انضمام' : roles[m['role']] ?? 'عضو'),
            trailing: request
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                        tooltip: 'قبول',
                        onPressed: () => change('approve', {'code': m['code']}),
                        icon: const Icon(Icons.check_circle,
                            color: Colors.green)),
                    IconButton(
                        tooltip: 'رفض',
                        onPressed: () => change('reject', {'code': m['code']}),
                        icon: const Icon(Icons.close))
                  ])
                : editable
                    ? PopupMenuButton<String>(
                        onSelected: (a) async {
                          if (a == 'kick' &&
                              !await confirm("طرد ${m['name']}؟")) {
                            return;
                          }
                          if (mounted) await change(a, {'code': m['code']});
                        },
                        itemBuilder: (_) => [
                              if (leader)
                                m['role'] == 'deputy'
                                    ? const PopupMenuItem(
                                        value: 'demote',
                                        child: Text('إلغاء النيابة'))
                                    : const PopupMenuItem(
                                        value: 'promote',
                                        child: Text('تعيين نائب')),
                              const PopupMenuItem(
                                  value: 'kick', child: Text('طرد العضو'))
                            ])
                    : null));
  }

  Future<void> play() async {
    setState(() => busy = true);
    try {
      final sheet = await api.get('tribe/questions');
      if (!mounted) return;
      final result = await Navigator.push<Map>(
          context, MaterialPageRoute(builder: (_) => TribeQuiz(sheet)));
      if (mounted && result != null) {
        say("أضفت ${result['score']} من ${result['total']} نقاط لقبيلتك");
      }
    } catch (e) {
      if (mounted) say(e);
    } finally {
      if (mounted) {
        busy = false;
        await load();
      }
    }
  }

  Future<void> challenge(String week) async {
    final subject = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              const ListTile(title: Text('اختر مادة البطولة')),
              for (final x in [
                'شامل وزاري',
                'الفيزياء',
                'الكيمياء',
                'الأحياء',
                'الرياضيات',
                'اللغة العربية',
                'اللغة الإنكليزية',
                'التربية الإسلامية'
              ])
                ListTile(title: Text(x), onTap: () => Navigator.pop(ctx, x))
            ])));
    if (mounted && subject != null) {
      await change('challenge', {'subject': subject, 'week': week});
    }
  }

  Widget warCard(Map war, {bool previous = false}) {
    final own = war['mine'],
        other = war['rival'],
        cup = war['cup'],
        week = war['week'];
    final a = own['seconds'] as int, b = (other?['seconds'] ?? 0) as int;
    final result = a == b
        ? 'تعادل'
        : a > b
            ? (previous ? 'فازت قبيلتك' : 'قبيلتك تتقدّم')
            : (previous ? 'فاز الخصم' : 'الخصم يتقدّم');
    Widget side(Map t, int secs) => Expanded(
            child: Column(children: [
          TribeArt(t['avatar'], size: 56),
          const SizedBox(height: 8),
          Text(t['name'],
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          Text(time(secs), textAlign: TextAlign.center)
        ]));
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Text(
                  "${previous ? 'نتيجة الأسبوع الماضي' : 'مواجهة الأسبوع'} • $week"),
              const SizedBox(height: 16),
              if (other == null) ...[
                Text(time(a)),
                Text(previous
                    ? 'لا توجد مواجهة محفوظة'
                    : 'بانتظار قبيلة منافسة • المطابقة تلقائية')
              ] else ...[
                Row(children: [
                  side(team!, a),
                  const Icon(Icons.bolt, color: Colors.amber),
                  side(other, b)
                ]),
                const SizedBox(height: 14),
                LinearProgressIndicator(
                    value: a + b == 0 ? 0.5 : a / (a + b),
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(8),
                    backgroundColor: Colors.orange.shade300),
                const SizedBox(height: 8),
                Text(result),
                const Divider(height: 32),
                const Text('بطولة الأسئلة',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                if (cup == null || cup['state'] == 'declined') ...[
                  if (!previous && leader)
                    FilledButton.icon(
                        onPressed: () => challenge(week),
                        icon: const Icon(Icons.emoji_events_outlined),
                        label: const Text('تحدَّ القبيلة المنافسة'))
                  else
                    const Text('لا توجد بطولة نشطة')
                ] else ...[
                  Text(cup['subject']),
                  if (cup['state'] == 'pending') ...[
                    if (leader && !previous && cup['host'] != team!['id'])
                      Wrap(children: [
                        FilledButton(
                            onPressed: () => change('accept', {'week': week}),
                            child: const Text('قبول البطولة')),
                        TextButton(
                            onPressed: () => change('decline', {'week': week}),
                            child: const Text('رفض'))
                      ])
                    else
                      Text(previous
                          ? 'انتهى الطلب'
                          : 'بانتظار موافقة قائد القبيلة المنافسة')
                  ] else ...[
                    Text("${own['points']}  مقابل  ${other['points']} نقطة",
                        style: Theme.of(context).textTheme.titleMedium),
                    if (!previous && home['attempt'] == null)
                      FilledButton(
                          onPressed: play,
                          child: const Text('شارك في البطولة')),
                    if (!previous && home['attempt'] != null)
                      Text(
                          "نتيجتك ${home['attempt']['score']} من ${home['attempt']['total']}")
                  ]
                ]
              ]
            ])));
  }

  List<Widget> dashboard() => [
        Card(
            color: const Color(0xff103e3b),
            child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                leading: TribeArt(team!['avatar'], size: 55),
                title: Text(team!['name'],
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: SelectableText(
                    "${roles[home['role']]} • ${team!['count']} / 500\n${team!['id']}",
                    style: const TextStyle(color: Colors.white)),
                trailing: leader
                    ? IconButton(
                        tooltip: 'إدارة القبيلة',
                        onPressed: () => edit('settings'),
                        icon: const Icon(Icons.settings, color: Colors.white))
                    : null)),
        if ((team!['notice'] ?? 0) > 0)
          ListTile(
              leading: const Icon(Icons.campaign),
              title: Text(notices[team!['notice']]),
              subtitle: const Text('إعلان القائد')),
        warCard(home['war']),
        const Text(
            'يبدأ الأسبوع السبت بتوقيت بغداد. قد يتأخر تحديث النتائج بضع دقائق.',
            textAlign: TextAlign.center),
        ListTile(
            leading: TribeArt(home['avatar'], member: true),
            title: const Text('صورتي في القبيلة'),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => edit('avatar')),
        OutlinedButton(
            onPressed: () async {
              try {
                final prior = await api.get('tribe/previous');
                if (mounted) {
                  await showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(
                          child: SingleChildScrollView(
                              child: warCard(prior, previous: true))));
                }
              } catch (e) {
                if (mounted) say(e);
              }
            },
            child: const Text('نتائج الأسبوع السابق')),
        if (!leader)
          TextButton(
              onPressed: () async {
                if (await confirm('مغادرة القبيلة؟') && mounted) {
                  await change('leave');
                }
              },
              child: const Text('مغادرة القبيلة'))
      ];
  @override
  Widget build(BuildContext context) {
    final pages = {
      if (team != null) 'home': 'قبيلتي',
      'search': 'اكتشف',
      'ranking': 'أفضل 20',
      if (team != null) 'members': 'الأعضاء',
      if (manager) 'requests': 'الطلبات'
    };
    return Scaffold(
        appBar: AppBar(title: const Text('حرب القبائل'), actions: [
          IconButton(
              tooltip: 'تحديث',
              onPressed: busy ? null : () => load(),
              icon: const Icon(Icons.refresh))
        ]),
        body: SafeArea(
            child: Column(children: [
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                for (final e in pages.entries)
                  Padding(
                      padding: const EdgeInsets.all(3),
                      child: ChoiceChip(
                          label: Text(e.value),
                          selected: e.key == tab,
                          onSelected: busy ? null : (_) => load(page: e.key)))
              ])),
          if (busy) const LinearProgressIndicator(),
          Expanded(
              child: AbsorbPointer(
                  absorbing: busy,
                  child: RefreshIndicator(
                      onRefresh: () => load(),
                      child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(14),
                          children: [
                            if (error != null)
                              TextButton(
                                  onPressed: () => load(),
                                  child: Text(
                                      'تعذر التحديث • أعد المحاولة\n$error')),
                            if (tab == 'home' && team != null) ...dashboard(),
                            if (tab == 'search') ...[
                              TextField(
                                  controller: query,
                                  textInputAction: TextInputAction.search,
                                  onSubmitted: (_) => load(),
                                  decoration: InputDecoration(
                                      hintText: 'ابحث باسم القبيلة أو رمزها',
                                      suffixIcon: IconButton(
                                          tooltip: 'بحث',
                                          icon: const Icon(Icons.search),
                                          onPressed: () => load()))),
                              const SizedBox(height: 12),
                              if (home['pending'] != null)
                                Card(
                                    child: ListTile(
                                        title: Text(home['pending']['name']),
                                        subtitle:
                                            const Text('بانتظار الموافقة'),
                                        trailing: TextButton(
                                            onPressed: () => change('cancel'),
                                            child: const Text('إلغاء الطلب'))))
                              else if (team == null)
                                FilledButton.icon(
                                    onPressed: () => edit('create'),
                                    icon: const Icon(Icons.add),
                                    label: const Text('تأسيس قبيلة')),
                              const SizedBox(height: 14),
                              Text(
                                  query.text.trim().isEmpty
                                      ? 'القبائل الرائجة'
                                      : 'نتائج البحث',
                                  style:
                                      Theme.of(context).textTheme.titleMedium)
                            ],
                            if (tab == 'ranking')
                              const Text('أكثر القبائل دراسة هذا الأسبوع',
                                  textAlign: TextAlign.center),
                            if (tab != 'home') ...[
                              if (items.isEmpty && !busy && error == null)
                                const ListTile(
                                    title: Text('لا توجد نتائج حالياً')),
                              for (var i = 0; i < items.length; i++)
                                if (tab == 'ranking' || tab == 'search')
                                  standing(items[i], i)
                                else
                                  person(items[i]),
                              if (cursor.isNotEmpty)
                                OutlinedButton(
                                    onPressed: () => load(more: true),
                                    child: const Text('عرض المزيد'))
                            ]
                          ]))))
        ])));
  }
}
