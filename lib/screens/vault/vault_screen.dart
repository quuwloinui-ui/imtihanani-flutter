import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/navigation/app_nav.dart';
import '../../core/theme/app_theme.dart';
import 'vault_art.dart';
import 'vault_round.dart';

class VaultEntry extends StatelessWidget {
  const VaultEntry({super.key, required this.account, required this.now});
  final String account;
  final int Function() now;
  @override
  Widget build(BuildContext context) {
    return VaultPanel(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => AppNav.push(
            context,
            VaultScreen(
              profile: 'student.$account',
              day: baghdadDay(DateTime.fromMillisecondsSinceEpoch(now())),
            ),
          ),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.key_rounded, color: gold, size: 18),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'تحدّي اليوم',
                              style: TextStyle(
                                color: gold,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'خزنة السادس',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        '٣ ألغاز · ٩ مفاتيح · تحدَّ صديقك',
                        style: TextStyle(
                          color: Color(0xffceefef),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8),
                VaultDial(size: 74),
                SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: Colors.white70,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class VaultScreen extends StatefulWidget {
  const VaultScreen({
    super.key,
    required this.day,
    required this.profile,
    this.invite,
    this.onExit,
  });
  final DateTime day;
  final String profile;
  final VaultInvite? invite;
  final VoidCallback? onExit;
  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final _scroll = ScrollController();
  final _poster = GlobalKey();
  VaultStore? _store;
  VaultRound? _round;
  bool _sharing = false;
  bool _volatile = false;
  int _week = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _store = VaultStore(
        await SharedPreferences.getInstance(),
        widget.profile,
      );
      _round = _store!.read(widget.day);
      _week = _store!.week(widget.day);
    } catch (_) {
      _round = VaultRound(widget.day);
      _volatile = true;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _play(String event) async {
    final r = _round!;
    final finished = r.complete;
    if (!r.play(event)) return;
    if (!finished && r.complete) _week++;
    setState(() {});
    if ((event == 'n' || r.revealed) && _scroll.hasClients) _scroll.jumpTo(0);
    if (_volatile) return;
    try {
      if (await _store!.save(r)) return;
    } catch (_) {
      // Storage may be blocked in a private browser. Play can still continue.
    }
    if (mounted) setState(() => _volatile = true);
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _round!.shareText));
      _message('نُسخ التحدّي مع الرابط');
    } catch (_) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('انسخ التحدّي'),
          content: SelectableText(_round!.shareText),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final boundary =
          _poster.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final box = context.findRenderObject()! as RenderBox;
      final origin = box.localToGlobal(Offset.zero) & box.size;
      final img = await boundary.toImage(pixelRatio: 3);
      final ByteData? bytes;
      try {
        bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        img.dispose();
      }
      if (!mounted || bytes == null) return;
      final result = await Share.shareXFiles(
        [
          XFile.fromData(
            bytes.buffer.asUint8List(),
            mimeType: 'image/png',
            name: 'imtihanati-vault.png',
          ),
        ],
        text: _round!.shareText,
        sharePositionOrigin: origin,
        fileNameOverrides: ['imtihanati-vault.png'],
      );
      if (result.status == ShareResultStatus.unavailable) {
        _message('يمكنك نسخ رابط التحدّي ومشاركته');
      }
    } catch (_) {
      _message('تعذّرت مشاركة الصورة. استخدم نسخ التحدّي.');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppTheme.colorsFor(Theme.of(context).brightness, null);
    final r = _round;
    final guest = widget.onExit != null;
    final target = widget.invite?.score;
    return Scaffold(
      appBar: AppBar(
        title: const Text('خزنة السادس'),
        automaticallyImplyLeading: !guest,
        actions: [
          if (guest)
            TextButton(
              onPressed: widget.onExit,
              child: const Text('امتحاناتي'),
            ),
        ],
      ),
      body: r == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 550),
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                    children: [
                      if (_volatile)
                        const Text(
                          'التخزين غير متاح، سيبقى تقدّمك لهذه الجلسة فقط.',
                        ),
                      if (widget.invite != null && target == null)
                        const Text(
                          'انتهت صلاحية التحدّي السابق. هذه خزنة اليوم.',
                        ),
                      if (target != null)
                        Container(
                          decoration: BoxDecoration(
                            color: c.accentSoft,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          padding: const EdgeInsets.all(14),
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              Icon(
                                Icons.people_outline_rounded,
                                color: c.accent,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  r.summary
                                      ? '${r.total == target
                                            ? "تعادلتما"
                                            : r.total > target
                                            ? "تفوّقت على صديقك"
                                            : "صديقك سبقك"} · نتيجتك ${r.total} مقابل $target'
                                      : 'تحدّي صديقك · $target من 9 مفاتيح\nنفس الألغاز، من دون تسجيل',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: c.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (!r.summary) ..._game(c, r) else ..._result(c, r),
                      if (guest) ...[
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: widget.onExit,
                          child: const Text('دخول منصة امتحاناتي'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  List<Widget> _game(AppThemeColors c, VaultRound r) {
    final lock = r.current;
    final solved = r.revealed && r.scores.last > 0;
    final hintCount = r.revealed ? 3 : 4 - r.keys;
    final failed = r.wrong.isNotEmpty;
    return [
      VaultPanel(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'القفل ${r.index + 1} من 3    ·    ‎${r.day.day}/${r.day.month}',
                      style: const TextStyle(
                        color: mint,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      lock.subject,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        for (int i = 0; i < 3; i++)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 5),
                            child: Icon(
                              i < r.scores.length
                                  ? (r.scores[i] > 0
                                        ? Icons.lock_open_rounded
                                        : Icons.close_rounded)
                                  : Icons.lock_outline_rounded,
                              color: i < r.scores.length
                                  ? mint
                                  : i == r.index
                                  ? gold
                                  : Colors.white38,
                              size: 18,
                            ),
                          ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${r.total} / 9',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              fontSize: 15,
                              color: gold,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              VaultDial(
                size: 92,
                open: solved,
                turn: r.index * 4 + 3 - r.keys + (solved ? 2 : 0),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      Container(
        decoration: c.panel(),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    r.revealed
                        ? (solved ? 'انفتح القفل!' : 'انتهت المحاولات')
                        : 'منو آني؟',
                    style: TextStyle(
                      color: c.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Semantics(
                  label: '${r.keys} مفاتيح',
                  child: Row(
                    children: [
                      for (int i = 0; i < 3; i++)
                        Icon(
                          Icons.key_rounded,
                          size: 24,
                          color: i < r.keys ? c.warn : c.line,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (r.revealed)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  lock.riddle.answer,
                  style: TextStyle(
                    color: c.primary,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            for (var i = 0; i < hintCount; i++) ...[
              if (i > 0)
                const Divider(height: 22)
              else
                const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.primarySoft,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        color: c.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      lock.riddle.clues[i],
                      textDirection:
                          RegExp(r'^[A-Za-z.… ]+[A-Za-z]')
                              .hasMatch(lock.riddle.clues[i])
                          ? TextDirection.ltr
                          : TextDirection.rtl,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.65,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (r.revealed) ...[
        Text(
          solved
              ? 'كسبت ${r.scores.last} من 3 مفاتيح'
              : 'راجع التلميحات لتثبيت المعلومة',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => _play('n'),
          child: Text(r.complete ? 'اعرض نتيجتي' : 'القفل التالي'),
        ),
      ] else ...[
        Text(
          failed
              ? 'استُبعد الجواب الخطأ وفُتح تلميح آخر.'
              : 'كل تلميح إضافي أو إجابة خاطئة يكلّفك مفتاحاً.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            color: c.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        for (final (i, answer) in lock.options.indexed) ...[
          Material(
            color: r.wrong.contains(i) ? c.noBg : c.surface,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: r.wrong.contains(i) ? null : () => _play('$i'),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: r.wrong.contains(i) ? c.noBg : c.field,
                      child: r.wrong.contains(i)
                          ? Icon(Icons.close_rounded, color: c.no, size: 20)
                          : Text(
                              'أبجد'[i],
                              style: TextStyle(
                                color: c.muted,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        answer,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: r.wrong.contains(i) ? c.no : c.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (r.keys > 1)
          TextButton.icon(
            onPressed: () => _play('h'),
            icon: const Icon(Icons.lightbulb_outline_rounded, size: 19),
            label: const Text('تلميح إضافي مقابل مفتاح'),
          ),
        const SizedBox(height: 4),
        Text(
          'جولة يومية جديدة عند منتصف الليل بتوقيت بغداد',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
      ],
    ];
  }

  List<Widget> _result(AppThemeColors c, VaultRound r) => [
    Text(
      r.total == 9
          ? 'فتحت الخزنة بلا تلميحات إضافية!'
          : r.scores.every((x) => x > 0)
          ? 'فتحت الأقفال الثلاثة!'
          : 'انتهت جولتك',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: c.text,
        fontSize: 20,
        fontWeight: FontWeight.w900,
      ),
    ),
    const SizedBox(height: 5),
    Text(
      'أكملت $_week من آخر 7 جولات على هذا الجهاز',
      textAlign: TextAlign.center,
      style: TextStyle(color: c.muted),
    ),
    const SizedBox(height: 16),
    ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: FittedBox(
        fit: BoxFit.fitWidth,
        child: RepaintBoundary(
          key: _poster,
          child: VaultPoster(round: r),
        ),
      ),
    ),
    const SizedBox(height: 14),
    FilledButton.icon(
      onPressed: _sharing ? null : _share,
      icon: const Icon(Icons.ios_share_rounded, size: 19),
      label: Text(_sharing ? 'تجهيز البطاقة…' : 'شارك البطاقة وتحدَّ صديقك'),
    ),
    TextButton.icon(
      onPressed: _copy,
      icon: const Icon(Icons.link_rounded),
      label: const Text('نسخ التحدّي مع الرابط'),
    ),
    Text(
      'بطاقة بلا اسم أو حلول. الرابط يفتح الألغاز نفسها لمدة 7 أيام من تاريخ الجولة.',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, color: c.muted),
    ),
    const SizedBox(height: 16),
    Container(
      decoration: c.panel(),
      child: ExpansionTile(
        title: const Text('راجع الحلول'),
        shape: const Border(),
        children: [
          for (final lock in r.locks)
            ListTile(
              title: Text(lock.riddle.answer),
              subtitle: Text(lock.riddle.clues.first),
            ),
        ],
      ),
    ),
  ];
}
