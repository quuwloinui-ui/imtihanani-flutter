import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../widgets/status_tag.dart';

part 'tournament_actions.dart';
part 'tournament_setup.dart';
part 'tournament_overview.dart';
part 'tournament_teams.dart';
part 'tournament_tree.dart';
part 'tournament_matches.dart';

class TournamentBracketScreen extends StatefulWidget {
  const TournamentBracketScreen({super.key, this.initialTournamentId});

  final String? initialTournamentId;

  @override
  State<TournamentBracketScreen> createState() =>
      _TournamentBracketScreenState();
}

class _TournamentBracketScreenState extends State<TournamentBracketScreen> {
  Map<String, dynamic>? _tournament;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _teamLabel;
  static const _teamLabels = [
    'نسور الرافدين', 'أبطال العراق', 'أسود الرافدين', 'صقور العراق',
    'أطباء الرافدين', 'نجوم العراق', 'صقور الرافدين', 'أبطال الرافدين',
    'نسور العراق', 'أسود العراق', 'نجوم الرافدين', 'أطباء العراق',
  ];
  final _teamCodeCtrl = TextEditingController();
  final _manageStudentCodeCtrl = TextEditingController();
  final _manageTeamIdCtrl = TextEditingController();
  final Map<String, dynamic> _answers = {};
  final GlobalKey _posterKey = GlobalKey();

  void _refresh(VoidCallback update) => setState(update);

  @override
  void initState() {
    super.initState();
    _load(id: widget.initialTournamentId);
  }

  @override
  void dispose() {
    _teamCodeCtrl.dispose();
    _manageStudentCodeCtrl.dispose();
    _manageTeamIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({String? id}) async {
    setState(() => _loading = true);
    try {
      final res = await QuizRepository.instance.activeTournament(id: id);
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>?;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _register({bool joinByCode = false}) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final prov = context.read<AuthProvider>().user?.prov ?? '';
      final res = await QuizRepository.instance.registerTournament({
        'tournamentId': trn['id'],
        if (joinByCode) 'teamCode': _teamCodeCtrl.text.trim(),
        if (!joinByCode && _teamLabel != null)
          'teamName': _teamLabel,
        if (prov.isNotEmpty) 'prov': prov,
      });
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم تسجيلك في البطولة بنجاح! 🏆');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _toggleReady(bool nextReady) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance
          .readyTournament(trn['id'].toString(), ready: nextReady);
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(
          context, nextReady ? 'أنت مستعد الآن للبدء! ✅' : 'تم إلغاء الاستعداد');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _renameTeamDialog(String currentName) async {
    final trn = _tournament;
    if (trn == null || _busy) return;
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('تسمية الفريق (صلاحية القائد)'),
        children: [
          for (final label in _teamLabels)
            if (label != currentName)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, label),
                child: Text(label),
              ),
        ],
      ),
    );
    if (newName == null || newName.length < 2) return;
    setState(() => _busy = true);
    try {
      final res = await QuizRepository.instance
          .renameTournamentTeam(trn['id'].toString(), newName);
      if (!mounted) return;
      setState(() {
        _tournament = res['tournament'] as Map<String, dynamic>? ?? _tournament;
        _busy = false;
      });
      showAppToast(context, 'تم تحديث اسم الفريق بنجاح ✏️');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppToast(context, e.toString(), isError: true);
    }
  }

  String _stageTitle(String stage) => switch (stage) {
        'registration' => 'التسجيل وتكوين الفرق',
        'groups' => 'دور المجموعات',
        'round32' => 'دور الـ 32',
        'round16' => 'دور الـ 16',
        'quarter' => 'ربع النهائي',
        'semi' => 'نصف النهائي',
        'final' => 'النهائي الكبير',
        'finished' => 'انتهت البطولة',
        _ => stage,
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.watch<ThemeProvider>().colors(context);
    final auth = context.watch<AuthProvider>();
    final role = auth.user?.role ?? 'student';
    final isManager = AppConstants.isManager(role);
    final isOwner = role == 'owner';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.surface,
          elevation: 0,
          title: Text(
            'مخطط البطولات الكبرى',
            style: TextStyle(
                color: colors.text, fontWeight: FontWeight.w800, fontSize: 17),
          ),
          iconTheme: IconThemeData(color: colors.text),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => _load(id: _tournament?['id']?.toString()),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _tournament == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, style: TextStyle(color: colors.muted)),
                        const SizedBox(height: 12),
                        ElevatedButton(
                            onPressed: () => _load(),
                            child: const Text('إعادة المحاولة')),
                      ],
                    ),
                  )
                : _tournament == null
                    ? _buildEmptyState(colors, isManager)
                    : _buildBody(colors, isManager, isOwner),
      ),
    );
  }

}
