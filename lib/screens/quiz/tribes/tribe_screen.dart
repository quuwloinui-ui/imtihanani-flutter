import '../../../core/utils/page_activity.dart';
import '../../../core/network/api_client.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../repositories/quiz_repository.dart';
import '../../../providers/auth_provider.dart';

import 'package:provider/provider.dart';

import 'tribe_art.dart';
import 'tribe_quiz.dart';

class TribeEntry extends StatelessWidget {
  const TribeEntry({super.key});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(23),
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: dark
                ? const [Color(0xff113f46), Color(0xff172e50)]
                : const [Color(0xff096568), Color(0xff214586)],
          ),
        ),
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const TribeScreen()),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 12, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'حرب القبائل',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        'نافس بقبيلتك في الدراسة والأسئلة',
                        style: TextStyle(
                          color: Color(0xffd8f7f5),
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                ExcludeSemantics(
                  child: SizedBox(
                    width: 79,
                    height: 60,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 1,
                          top: 1,
                          child: Transform.rotate(
                            angle: -.20,
                            child: const TribeArt(2, size: 45),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Transform.rotate(
                            angle: .16,
                            child: const TribeArt(0, size: 51),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_left_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
    'أحسنتم يا أبطال، واصلوا التقدّم',
  ];
  static const roles = {
    'leader': 'القائد',
    'deputy': 'نائب القائد',
    'member': 'عضو',
  };
  Map home = {};
  Map? get team => home['tribe'];
  bool get leader => home['role'] == 'leader';
  bool get manager => leader || home['role'] == 'deputy';
  List items = [];
  String tab = 'home', cursor = '';
  bool saving = false, loading = false, loaded = false;
  bool get busy => saving || loading;
  int _generation = 0;
  String _message(Object e) {
    if (e is ApiException &&
        e.statusCode == 404 &&
        e.message.trim() == 'غير موجود') {
      return 'خدمة القبائل غير متاحة على هذا الخادم. يلزم تحديث الخادم مع التطبيق.';
    }
    if (e is TimeoutException) return 'الاتصال بطيء. أعد المحاولة.';
    return '$e';
  }

  String? error;
  Timer? ticker;
  @override
  void initState() {
    super.initState();
    load();
    ticker = Timer.periodic(const Duration(seconds: 65), (_) {
      if (mounted &&
          !busy &&
          pageInForeground(context) &&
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

  void say(Object message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$message')));
  Future<void> load({String? page, bool more = false}) async {
    if (!mounted || saving || (more && loading)) return;
    final generation = ++_generation;
    bool current() => mounted && generation == _generation;
    final refreshHome =
        page == 'home' ||
        (page == null &&
            !more &&
            (tab == 'home' || !loaded || home['pending'] != null));
    setState(() {
      loading = true;
      error = null;
      if (page != null && page != tab) {
        items = [];
        cursor = '';
        tab = page;
      }
    });
    try {
      if (refreshHome) {
        final data = await api
            .get('tribe/home')
            .timeout(const Duration(seconds: 12));
        if (!current()) return;
        setState(() {
          home = data;
          loaded = true;
          if (team == null && tab == 'home') tab = 'search';
          if (team != null && tab == 'search') tab = 'home';
        });
      }
      if (tab != 'home') {
        final path = switch (tab) {
          'search' => 'search?q=${Uri.encodeQueryComponent(query.text.trim())}',
          'ranking' => 'ranking',
          _ => '$tab?after=${more ? Uri.encodeQueryComponent(cursor) : ''}',
        };
        final data = await api
            .get('tribe/$path')
            .timeout(const Duration(seconds: 12));
        if (!current()) return;
        items = [if (more) ...items, ...(data['items'] ?? data['rows'] ?? [])];
        cursor = data['next'] ?? '';
      }
    } catch (e) {
      if (!current()) return;
      error = _message(e);
      if (tab == 'home' && team == null) {
        tab = 'search';
        loaded = false;
      }
    } finally {
      if (current()) setState(() => loading = false);
    }
  }

  Future<void> change(
    String action, [
    Map<String, dynamic> fields = const {},
  ]) async {
    if (!mounted || saving) return;
    ++_generation;
    setState(() {
      saving = true;
      loading = false;
      error = null;
    });
    try {
      final response = await api.post('tribe/$action', fields);
      if (!mounted) return;
      if (action == 'create' && response['tribe'] is Map) {
        home = response;
        loaded = true;
      }
      final page =
          ['approve', 'reject', 'kick', 'promote', 'demote'].contains(action)
          ? tab
          : 'home';
      saving = false;
      await load(page: page);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = _message(e);
      });
      say(_message(e));
      if (e is ApiException && e.statusCode == 409 && team == null) {
        await load(page: 'home');
      }
    }
  }

  Future<bool> confirm(String title) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('تراجع'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> edit(String action) async {
    final create = action == 'create', member = action == 'avatar';
    int avatar = create
        ? 0
        : member
        ? home['avatar'] ?? 0
        : team?['avatar'] ?? 0;
    int notice = team?['notice'] ?? 0;
    String title = 'صقور الرافدين';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(
            create
                ? 'تأسيس قبيلة'
                : member
                ? 'صورتي في القبيلة'
                : 'شعار القبيلة والإعلان',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (create)
                  TextFormField(
                    initialValue: title,
                    maxLength: 30,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'اسم القبيلة',
                      helperText: 'اختر اسماً لائقاً دون روابط أو أرقام تواصل',
                      helperMaxLines: 2,
                    ),
                    onChanged: (value) => update(() => title = value.trim()),
                  ),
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
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              width: 2,
                              color: i == avatar
                                  ? Theme.of(ctx).colorScheme.primary
                                  : Colors.transparent,
                            ),
                          ),
                          child: TribeArt(i, member: member, size: 42),
                        ),
                      ),
                  ],
                ),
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
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(notices[i]),
                          ),
                        ),
                    ],
                    onChanged: (v) => update(() => notice = v!),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('تراجع'),
            ),
            FilledButton(
              onPressed: create && title.length < 3
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: Text(create ? 'تأسيس' : 'حفظ'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await change(action, {
        'avatar': avatar,
        if (create) 'title': title,
        if (action == 'settings') 'notice': notice,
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
        subtitle: Text(
          rank ? time(m['seconds']) : "${m['count']} / 500  •  ${m['id']}",
        ),
        trailing: !rank && team == null && home['pending'] == null
            ? TextButton(
                onPressed: m['count'] >= 500
                    ? null
                    : () async {
                        if (await confirm("طلب الانضمام إلى ${m['name']}؟") &&
                            mounted) {
                          await change('join', {'id': m['id']});
                        }
                      },
                child: Text(m['count'] >= 500 ? 'مكتملة' : 'انضمام'),
              )
            : null,
      ),
    );
  }

  Widget person(Map m) {
    final mine = m['code'] == home['code'], request = tab == 'requests';
    final editable =
        !mine &&
        manager &&
        m['role'] != 'leader' &&
        (leader || m['role'] == 'member');
    return Card(
      child: ListTile(
        leading: TribeArt(m['avatar'], member: true),
        title: Text(m['name']),
        subtitle: Text(request ? 'طلب انضمام' : roles[m['role']] ?? 'عضو'),
        trailing: request
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'قبول',
                    onPressed: () => change('approve', {'code': m['code']}),
                    icon: const Icon(Icons.check_circle, color: Colors.green),
                  ),
                  IconButton(
                    tooltip: 'رفض',
                    onPressed: () => change('reject', {'code': m['code']}),
                    icon: const Icon(Icons.close),
                  ),
                ],
              )
            : editable
            ? PopupMenuButton<String>(
                onSelected: (a) async {
                  if (a == 'kick' && !await confirm("طرد ${m['name']}؟")) {
                    return;
                  }
                  if (mounted) await change(a, {'code': m['code']});
                },
                itemBuilder: (_) => [
                  if (leader)
                    m['role'] == 'deputy'
                        ? const PopupMenuItem(
                            value: 'demote',
                            child: Text('إلغاء النيابة'),
                          )
                        : const PopupMenuItem(
                            value: 'promote',
                            child: Text('تعيين نائب'),
                          ),
                  const PopupMenuItem(value: 'kick', child: Text('طرد العضو')),
                ],
              )
            : null,
      ),
    );
  }

  Future<void> play() async {
    if (saving) return;
    ++_generation;
    setState(() {
      saving = true;
      loading = false;
    });
    try {
      final sheet = await api.get('tribe/questions');
      if (!mounted) return;
      final result = await Navigator.push<Map>(
        context,
        MaterialPageRoute(builder: (_) => TribeQuiz(sheet)),
      );
      if (mounted && result != null) {
        say("أضفت ${result['score']} من ${result['total']} نقاط لقبيلتك");
      }
    } catch (e) {
      if (mounted) say(e);
    } finally {
      if (mounted) {
        saving = false;
        await load();
      }
    }
  }

  Future<void> challenge(String week) async {
    final subject = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('اختر مادة البطولة')),
            for (final x in [
              'شامل وزاري',
              'الفيزياء',
              'الكيمياء',
              'الأحياء',
              'الرياضيات',
              'اللغة العربية',
              'اللغة الإنكليزية',
              'التربية الإسلامية',
            ])
              ListTile(title: Text(x), onTap: () => Navigator.pop(ctx, x)),
          ],
        ),
      ),
    );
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
      child: Column(
        children: [
          TribeArt(t['avatar'], size: 56),
          const SizedBox(height: 8),
          Text(
            t['name'],
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          Text(time(secs), textAlign: TextAlign.center),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              "${previous ? 'نتيجة الأسبوع الماضي' : 'مواجهة الأسبوع'} • $week",
            ),
            const SizedBox(height: 16),
            if (other == null) ...[
              Text(time(a)),
              Text(
                previous
                    ? 'لا توجد مواجهة محفوظة'
                    : 'بانتظار قبيلة منافسة • المطابقة تلقائية',
              ),
            ] else ...[
              Row(
                children: [
                  side(team!, a),
                  const Icon(Icons.bolt, color: Colors.amber),
                  side(other, b),
                ],
              ),
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: a + b == 0 ? 0.5 : a / (a + b),
                minHeight: 9,
                borderRadius: BorderRadius.circular(8),
                backgroundColor: Colors.orange.shade300,
              ),
              const SizedBox(height: 8),
              Text(result),
              const Divider(height: 32),
              const Text(
                'بطولة الأسئلة',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              if (cup == null || cup['state'] == 'declined') ...[
                if (!previous && leader)
                  FilledButton.icon(
                    onPressed: () => challenge(week),
                    icon: const Icon(Icons.emoji_events_outlined),
                    label: const Text('تحدَّ القبيلة المنافسة'),
                  )
                else
                  const Text('لا توجد بطولة نشطة'),
              ] else ...[
                Text(cup['subject']),
                if (cup['state'] == 'pending') ...[
                  if (leader && !previous && cup['host'] != team!['id'])
                    Wrap(
                      children: [
                        FilledButton(
                          onPressed: () => change('accept', {'week': week}),
                          child: const Text('قبول البطولة'),
                        ),
                        TextButton(
                          onPressed: () => change('decline', {'week': week}),
                          child: const Text('رفض'),
                        ),
                      ],
                    )
                  else
                    Text(
                      previous
                          ? 'انتهى الطلب'
                          : 'بانتظار موافقة قائد القبيلة المنافسة',
                    ),
                ] else ...[
                  Text(
                    "${own['points']}  مقابل  ${other['points']} نقطة",
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (!previous && home['attempt'] == null)
                    FilledButton(
                      onPressed: play,
                      child: const Text('شارك في البطولة'),
                    ),
                  if (!previous && home['attempt'] != null)
                    Text(
                      "نتيجتك ${home['attempt']['score']} من ${home['attempt']['total']}",
                    ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> dashboard() => [
    Card(
      color: const Color(0xff103e3b),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: TribeArt(team!['avatar'], size: 55),
        title: Text(
          team!['name'],
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: SelectableText(
          "${roles[home['role']]} • ${team!['count']} / 500\n${team!['id']}",
          style: const TextStyle(color: Colors.white),
        ),
        trailing: leader
            ? IconButton(
                tooltip: 'إدارة القبيلة',
                onPressed: () => edit('settings'),
                icon: const Icon(Icons.settings, color: Colors.white),
              )
            : null,
      ),
    ),
    if ((team!['notice'] ?? 0) > 0)
      ListTile(
        leading: const Icon(Icons.campaign),
        title: Text(notices[team!['notice']]),
        subtitle: const Text('إعلان القائد'),
      ),
    if (home['war'] is Map)
      warCard(home['war'])
    else
      TextButton.icon(
        onPressed: () => load(page: 'home'),
        icon: const Icon(Icons.refresh),
        label: const Text('تحديث مواجهة الأسبوع'),
      ),
    const Text(
      'يبدأ الأسبوع السبت بتوقيت بغداد. قد يتأخر تحديث النتائج بضع دقائق.',
      textAlign: TextAlign.center,
    ),
    ListTile(
      leading: TribeArt(home['avatar'], member: true),
      title: const Text('صورتي في القبيلة'),
      trailing: const Icon(Icons.edit_outlined),
      onTap: () => edit('avatar'),
    ),
    OutlinedButton(
      onPressed: () async {
        try {
          final prior = await api.get('tribe/previous');
          if (mounted) {
            await showDialog<void>(
              context: context,
              builder: (_) => Dialog(
                child: SingleChildScrollView(
                  child: warCard(prior, previous: true),
                ),
              ),
            );
          }
        } catch (e) {
          if (mounted) say(e);
        }
      },
      child: const Text('نتائج الأسبوع السابق'),
    ),
    if (!leader)
      TextButton(
        onPressed: () async {
          if (await confirm('مغادرة القبيلة؟') && mounted) {
            await change('leave');
          }
        },
        child: const Text('مغادرة القبيلة'),
      ),
  ];
  @override
  Widget build(BuildContext context) {
    final pages = {
      if (team != null) 'home': 'قبيلتي',
      'search': 'اكتشف',
      'ranking': 'أفضل 20',
      if (team != null) 'members': 'الأعضاء',
      if (manager) 'requests': 'الطلبات',
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('حرب القبائل'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: busy ? null : () => load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final e in pages.entries)
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: ChoiceChip(
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              e.value,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          showCheckmark: false,
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 3,
                          ),
                          selected: e.key == tab,
                          onSelected: saving ? null : (_) => load(page: e.key),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (busy) const LinearProgressIndicator(),
            Expanded(
              child: AbsorbPointer(
                absorbing: saving,
                child: RefreshIndicator(
                  onRefresh: () => load(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(14),
                    children: [
                      if (error != null)
                        TextButton(
                          onPressed: () => load(),
                          child: Text('تعذر التحديث • أعد المحاولة\n$error'),
                        ),
                      if (tab == 'home' && team != null) ...dashboard(),
                      if (tab == 'search') ...[
                        TextField(
                          controller: query,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => load(page: 'search'),
                          decoration: InputDecoration(
                            hintText: 'ابحث باسم القبيلة أو رمزها',
                            suffixIcon: IconButton(
                              tooltip: 'بحث',
                              icon: const Icon(Icons.search),
                              onPressed: () => load(page: 'search'),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (home['pending'] != null)
                          Card(
                            child: ListTile(
                              title: Text(home['pending']['name']),
                              subtitle: const Text('بانتظار الموافقة'),
                              trailing: TextButton(
                                onPressed: () => change('cancel'),
                                child: const Text('إلغاء الطلب'),
                              ),
                            ),
                          )
                        else if (team == null)
                          FilledButton.icon(
                            onPressed: () => edit('create'),
                            icon: const Icon(Icons.add),
                            label: const Text('تأسيس قبيلة'),
                          ),
                        const SizedBox(height: 14),
                        Text(
                          query.text.trim().isEmpty
                              ? 'القبائل الرائجة'
                              : 'نتائج البحث',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                      if (tab == 'ranking')
                        const Text(
                          'أكثر القبائل دراسة هذا الأسبوع',
                          textAlign: TextAlign.center,
                        ),
                      if (tab != 'home') ...[
                        if (items.isEmpty && !busy && error == null)
                          const ListTile(title: Text('لا توجد نتائج حالياً')),
                        for (var i = 0; i < items.length; i++)
                          if (tab == 'ranking' || tab == 'search')
                            standing(items[i], i)
                          else
                            person(items[i]),
                        if (cursor.isNotEmpty)
                          OutlinedButton(
                            onPressed: () => load(more: true),
                            child: const Text('عرض المزيد'),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TribeAdminEntry extends StatelessWidget {
  const TribeAdminEntry({super.key});
  @override
  Widget build(BuildContext context) {
    final role = context.watch<AuthProvider?>()?.user?.role;
    if (role != 'admin' && role != 'owner') return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: const Icon(Icons.shield_outlined),
        title: const Text('إدارة القبائل'),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const _TribeAdmin()),
        ),
      ),
    );
  }
}

class _TribeAdmin extends StatefulWidget {
  const _TribeAdmin();
  @override
  State<_TribeAdmin> createState() => _TribeAdminState();
}

class _TribeAdminState extends State<_TribeAdmin> {
  final field = TextEditingController();
  final api = QuizRepository.instance.api;
  final rows = <Map>[];
  String next = '', term = '';
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  Future<void> load({bool more = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      if (!more) {
        term = field.text.trim();
        next = '';
        rows.clear();
      }
    });
    try {
      final res = await api.get(
        'tribe/search?q=${Uri.encodeQueryComponent(term)}&after=$next',
      );
      if (!mounted) return;
      rows.addAll((res['items'] as List).whereType<Map>());
      next = res['next'] ?? '';
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove(Map row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف القبيلة نهائياً؟'),
        content: Text(
          "سيُلغى انضمام الأعضاء والطلبات المعلّقة في «${row['name']}». لا يمكن التراجع عن الحذف.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف القبيلة'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await api.post('tribe/delete', {'id': row['id']});
      if (!mounted) return;
      rows.remove(row);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم حذف القبيلة')));
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('إدارة القبائل')),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            TextField(
              controller: field,
              onSubmitted: (_) => load(),
              decoration: InputDecoration(
                hintText: 'ابحث باسم القبيلة أو رمزها',
                suffixIcon: IconButton(
                  tooltip: 'بحث',
                  onPressed: busy ? null : () => load(),
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              TextButton(
                onPressed: () => load(),
                child: Text('$error • إعادة المحاولة'),
              ),
            if (!busy && error == null && rows.isEmpty)
              const Text('لا توجد نتائج'),
            Expanded(
              child: ListView.builder(
                itemCount: rows.length + (next.isEmpty ? 0 : 1),
                itemBuilder: (_, i) {
                  if (i == rows.length) {
                    return TextButton(
                      onPressed: busy ? null : () => load(more: true),
                      child: const Text('عرض المزيد'),
                    );
                  }
                  final m = rows[i];
                  return ListTile(
                    leading: TribeArt(m['avatar'] ?? 0, size: 40),
                    title: Text(m['name']),
                    subtitle: Text(m['id']),
                    trailing: IconButton(
                      tooltip: 'حذف القبيلة',
                      icon: Icon(
                        Icons.delete_outline,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: busy ? null : () => remove(m),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
