import '../../core/utils/page_activity.dart';
import 'iraq_map_data.dart';

import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../widgets/status_tag.dart';

class ConquestMapScreen extends StatefulWidget {
  const ConquestMapScreen({super.key});

  @override
  State<ConquestMapScreen> createState() => _ConquestMapScreenState();
}

class _ConquestMapScreenState extends State<ConquestMapScreen> {
  Map<String, dynamic>? _conquest;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  static const Map<String, Color> _provColors = {
    'بغداد': Color(0xFF0EA5E9),
    'البصرة': Color(0xFF10B981),
    'نينوى': Color(0xFF8B5CF6),
    'أربيل': Color(0xFFF59E0B),
    'كركوك': Color(0xFFEF4444),
    'النجف': Color(0xFF14B8A6),
    'كربلاء': Color(0xFFEC4899),
    'بابل': Color(0xFF6366F1),
    'الأنبار': Color(0xFFD97706),
    'ديالى': Color(0xFF22C55E),
    'ذي قار': Color(0xFF3B82F6),
    'واسط': Color(0xFFA855F7),
    'ميسان': Color(0xFF06B6D4),
    'صلاح الدين': Color(0xFFF97316),
    'المثنى': Color(0xFF84CC16),
    'القادسية': Color(0xFFE11D48),
    'دهوك': Color(0xFF2563EB),
    'السليمانية': Color(0xFF059669),
  };

  @override
  void initState() {
    super.initState();
    _load();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !pageInForeground(context)) return;
      final window = _conquest?['window'];
      if (window == null) return;
      final remaining = (window[window['open'] ? 'end' : 'next'] as int) - _now;
      if (!_loading &&
          !_busy &&
          (remaining <= 0 || _clock.tick % 30 == 0) &&
          _clock.tick % 5 == 0) {
        _load();
      } else {
        _seconds.value++;
      }
    });
  }

  final _seconds = ValueNotifier(0);
  bool _fetching = false;
  late final Timer _clock;
  int _offset = 0;
  int get _now => DateTime.now().millisecondsSinceEpoch + _offset;
  @override
  void dispose() {
    _clock.cancel();
    _seconds.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_fetching) return;
    _fetching = true;
    if (_conquest == null) setState(() => _loading = true);
    try {
      final res = await QuizRepository.instance.conquestMap();
      if (!mounted) return;
      setState(() {
        _conquest = res['conquest'] as Map<String, dynamic>?;
        _offset =
            (_conquest?['window']?['now'] ??
                DateTime.now().millisecondsSinceEpoch) -
            DateTime.now().millisecondsSinceEpoch;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    } finally {
      _fetching = false;
    }
  }

  Color _colorForProv(String prov) =>
      _provColors[prov] ?? const Color(0xFF64748B);

  Future<void> _openTerritorySheet(
    AppThemeColors colors,
    Map<String, dynamic> ter,
    bool isManager,
  ) async {
    final prov = (ter['prov'] ?? '').toString();
    final controllerProv = (ter['controllerProv'] ?? prov).toString();
    final inv = ter['activeInvasion'] as Map<String, dynamic>?;
    final user = context.read<AuthProvider>().user;
    final myProv = user?.prov.trim() ?? '';
    final isStudent = user?.role == 'student';
    final canLaunch =
        isStudent &&
        myProv.isNotEmpty &&
        controllerProv != myProv &&
        _conquest?['window']?['open'] == true;

    if (inv != null) {
      await _openBattleDialog(colors, inv, isManager);
      return;
    }

    String pickedSubj = 'الفيزياء';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text('محافظة $prov'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'السيطرة الحالية: $controllerProv',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                if (canLaunch)
                  DropdownButtonFormField<String>(
                    initialValue: pickedSubj,
                    decoration: const InputDecoration(
                      labelText: 'مادة الغزو العلمي',
                    ),
                    items:
                        const [
                              'الفيزياء',
                              'الكيمياء',
                              'الأحياء',
                              'الرياضيات',
                              'شامل وزاري',
                            ]
                            .map(
                              (s) => DropdownMenuItem(value: s, child: Text(s)),
                            )
                            .toList(),
                    onChanged: (v) {
                      if (v != null) setDlg(() => pickedSubj = v);
                    },
                  )
                else
                  Text(
                    !isStudent
                        ? 'متابعة الخريطة متاحة للإدارة.'
                        : myProv.isEmpty
                        ? 'حدّد محافظتك في حسابك للمشاركة.'
                        : controllerProv == myProv
                        ? 'محافظتك تسيطر على هذه الأرض بأمان'
                        : 'الغارة مغلقة الآن. يمكنك المشاركة في الغارة المقبلة.',
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إغلاق'),
              ),
              if (canLaunch)
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.flash_on_rounded, size: 18),
                  label: Text(
                    prov == myProv ? 'استرجاع محافظتي' : 'إعلان غزو علمي',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || ok != true || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.launchConquest(
        prov,
        pickedSubj,
        attackerProv: myProv.isNotEmpty ? myProv : null,
      );
      if (!mounted) return;
      setState(() {
        _conquest = res['conquest'] as Map<String, dynamic>? ?? _conquest;
        _busy = false;
      });
      showAppToast(context, 'تم إعلان الغزو العلمي على $prov!');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _openBattleDialog(
    AppThemeColors colors,
    Map<String, dynamic> inv,
    bool isManager,
  ) async {
    final qs = context.read<AuthProvider>().user?.role != 'student'
        ? const <Map<String, dynamic>>[]
        : (inv['questions'] as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              const [];
    final Map<String, dynamic> answers = {};
    final alreadyFought = inv['alreadyFought'] == true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Directionality(
          textDirection: TextDirection.rtl,
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            maxChildSize: 0.94,
            builder: (_, scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'معركة ${inv['targetProv']} (${inv['subject']})',
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${inv['attackerProv']}: ${inv['attackerScore']} ن  •  ${inv['targetProv']}: ${inv['defenderScore']} ن',
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 12),
                if (qs.isEmpty)
                  const Text(
                    'يمكنك متابعة النتيجة. المشاركة مقتصرة على طلاب المحافظتين.',
                  )
                else if (alreadyFought)
                  Text(
                    'لقد قاتلت في هذه المعركة بالفعل',
                    style: TextStyle(
                      color: colors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else ...[
                  ...qs.map((q) {
                    final qid = q['id'].toString();
                    final type = (q['type'] ?? 'mcq').toString();
                    final opts =
                        (q['opts'] as List?)
                            ?.map((e) => e.toString())
                            .toList() ??
                        const [];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (q['t'] ?? '').toString(),
                            style: TextStyle(
                              color: colors.text,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (type == 'written' || type == 'fill')
                            TextField(
                              onChanged: (v) => answers[qid] = v,
                              decoration: const InputDecoration(
                                hintText: 'اكتب الجواب...',
                              ),
                            )
                          else
                            ...List.generate(opts.length, (i) {
                              final picked = answers[qid] == i;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: InkWell(
                                  onTap: () => setSheet(() => answers[qid] = i),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: picked
                                          ? colors.primarySoft
                                          : colors.bg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: picked
                                            ? colors.primary
                                            : colors.border,
                                      ),
                                    ),
                                    child: Text(
                                      opts[i],
                                      style: TextStyle(
                                        color: colors.text,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                    );
                  }),
                  ElevatedButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            Navigator.pop(ctx);
                            await _submitFight(inv['id'].toString(), answers);
                          },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 46),
                    ),
                    child: const Text('إرسال نقاط القتال'),
                  ),
                ],
                if (isManager) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            Navigator.pop(ctx);
                            await _resolveInvasion(inv['id'].toString());
                          },
                    child: const Text('حسم المعركة الآن (المدير)'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submitFight(
    String invasionId,
    Map<String, dynamic> answers,
  ) async {
    setState(() => _busy = true);
    try {
      final prov = context.read<AuthProvider>().user?.prov ?? '';
      final res = await QuizRepository.instance.fightConquest(
        invasionId,
        answers,
        prov: prov.isNotEmpty ? prov : null,
      );
      if (!mounted) return;
      setState(() {
        _conquest = res['conquest'] as Map<String, dynamic>? ?? _conquest;
        _busy = false;
      });
      showAppToast(context, 'أضفت ${res['score']} نقطة لمحافظتك!');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _resolveInvasion(String invasionId) async {
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance.resolveConquest(invasionId);
      if (!mounted) return;
      setState(() {
        _conquest = res['conquest'] as Map<String, dynamic>? ?? _conquest;
        _busy = false;
      });
      showAppToast(context, 'تم حسم المعركة وتحديث الخريطة!');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watch<ThemeProvider>().colors(context);
    final role = context.watch<AuthProvider>().user?.role ?? 'student';
    final isManager = AppConstants.isAdmin(role);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.surface,
          elevation: 0,
          title: Text(
            'غزو خريطة العراق',
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          iconTheme: IconThemeData(color: colors.text),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _load,
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _conquest == null
            ? Center(
                child: Text(_error!, style: TextStyle(color: colors.muted)),
              )
            : _buildBody(colors, isManager),
      ),
    );
  }

  Widget _buildBody(AppThemeColors colors, bool isManager) {
    final c = _conquest ?? const {};
    final territories =
        (c['territories'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        const [];
    final dom =
        (c['dominanceLeaderboard'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        const [];
    final top = dom.isNotEmpty ? dom.first : null;
    final w = c['window'];
    final open = w?['open'] == true;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        ValueListenableBuilder<int>(
          valueListenable: _seconds,
          builder: (context, _, child) {
            final left = Duration(
              milliseconds: ((w?[open ? 'end' : 'next'] ?? _now) - _now)
                  .clamp(0, 10800000)
                  .toInt(),
            );

            return Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      open ? Icons.bolt : Icons.schedule,
                      color: colors.primary,
                    ),
                    title: Text(
                      open
                          ? 'الغارة جارية • شارك مع محافظتك'
                          : 'الغارة المقبلة',
                    ),
                    subtitle: const Text('كل 3 ساعات • 30 دقيقة بتوقيت بغداد'),
                    trailing: Text(
                      left.toString().split('.').first,
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                  LinearProgressIndicator(
                    value:
                        1 -
                        left.inSeconds /
                            (open ? 1800 : 9000).clamp(left.inSeconds, 10800),
                  ),
                ],
              ),
            );
          },
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.primary.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              Icon(Icons.public_rounded, color: colors.primary, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      top != null
                          ? 'الأكثر سيطرة: ${top['prov']} (${top['controlled']} محافظات)'
                          : 'خريطة الـ 18 محافظة',
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      'معارك نشطة الآن: ${c['activeInvasionCount'] ?? 0} · اضغط على أي محافظة للغزو أو الدفاع',
                      style: TextStyle(color: colors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'خريطة العراق • كبّر بإصبعين واضغط للمشاركة',
                style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 10),
              Directionality(
                textDirection: TextDirection.ltr,
                child: AspectRatio(
                  aspectRatio: iraqMapAspect,
                  child: LayoutBuilder(
                    builder: (ctx, box) {
                      final size = Size(box.maxWidth, box.maxHeight);
                      if (_mapSize != size) {
                        _mapSize = size;
                        _map = IraqMapGeometry(size);
                      }
                      final geometry = _map!;
                      return InteractiveViewer(
                        maxScale: 4,
                        child: GestureDetector(
                          onTapUp: (details) {
                            final hitProv = geometry.provinceAt(
                              details.localPosition,
                            );
                            if (hitProv != null) {
                              final ter = territories
                                  .cast<Map<String, dynamic>?>()
                                  .firstWhere(
                                    (t) => t?['prov'] == hitProv,
                                    orElse: () => null,
                                  );
                              if (ter != null) {
                                _openTerritorySheet(colors, ter, isManager);
                              }
                            }
                          },
                          child: CustomPaint(
                            size: size,
                            painter: _IraqMapPainter(
                              geometry: geometry,
                              territories: territories,
                              colorForProv: _colorForProv,
                              textColor: colors.text,
                              dangerColor: colors.danger,
                              surfaceColor: colors.surface,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: territories.map((ter) {
            final prov = (ter['prov'] ?? '').toString();
            final ctrl = (ter['controllerProv'] ?? prov).toString();
            final atk = ter['status'] == 'under_attack';
            final occ = ter['isOccupied'] == true;
            final accent = _colorForProv(ctrl);
            return InkWell(
              onTap: () => _openTerritorySheet(colors, ter, isManager),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: atk ? colors.danger : accent),
                ),
                child: Text(
                  atk
                      ? '$prov • هجوم'
                      : occ
                      ? '$prov ← $ctrl'
                      : prov,
                  style: TextStyle(
                    color: atk ? colors.danger : colors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Size? _mapSize;
  IraqMapGeometry? _map;
}

class _IraqMapPainter extends CustomPainter {
  final IraqMapGeometry geometry;
  _IraqMapPainter({
    required this.geometry,
    required this.territories,
    required this.colorForProv,
    required this.textColor,
    required this.dangerColor,
    required this.surfaceColor,
  });

  final List<Map<String, dynamic>> territories;
  final Color Function(String) colorForProv;
  final Color textColor;
  final Color dangerColor;
  final Color surfaceColor;

  @override
  void paint(Canvas canvas, Size size) {
    final mapByProv = {
      for (final t in territories) (t['prov'] ?? '').toString(): t,
    };

    for (final entry in geometry.paths.entries) {
      final prov = entry.key;
      final path = entry.value;
      final ter = mapByProv[prov];
      final ctrlProv = (ter?['controllerProv'] ?? prov).toString();
      final underAttack = ter?['status'] == 'under_attack';

      final accent = colorForProv(ctrlProv);

      final fillPaint = Paint()
        ..color = accent.withValues(alpha: underAttack ? 0.45 : 0.28)
        ..style = PaintingStyle.fill;
      canvas.drawPath(path, fillPaint);

      final strokePaint = Paint()
        ..color = underAttack ? dangerColor : accent
        ..strokeWidth = underAttack ? 2.4 : 1.3
        ..style = PaintingStyle.stroke;
      canvas.drawPath(path, strokePaint);
    }
    for (final entry in geometry.labels.entries) {
      final prov = entry.key;
      final point = entry.value;
      final ter = mapByProv[prov];
      final attack = ter?['status'] == 'under_attack';
      final occupied = ter?['isOccupied'] == true;
      final tp = TextPainter(
        text: TextSpan(
          text: prov,
          style: TextStyle(
            fontFamily: 'Cairo',
            height: 1.25,
            color: textColor,
            fontSize: (size.width / 38).clamp(7.0, 12.0),
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      final bounds = Rect.fromCenter(
        center: point,
        width: tp.width + 5,
        height: tp.height + 2,
      );
      final plate = RRect.fromRectAndRadius(bounds, const Radius.circular(5));
      canvas.drawRRect(
        plate,
        Paint()..color = surfaceColor.withValues(alpha: .94),
      );
      if (attack || occupied) {
        canvas.drawRRect(
          plate,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.15
            ..color = attack
                ? dangerColor
                : colorForProv(ter!['controllerProv'] ?? prov),
        );
      }
      tp.paint(canvas, point - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _IraqMapPainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.territories != territories ||
      oldDelegate.textColor != textColor ||
      oldDelegate.dangerColor != dangerColor ||
      oldDelegate.surfaceColor != surfaceColor;
}
