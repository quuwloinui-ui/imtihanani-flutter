import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/theme/theme_provider.dart';
import '../models/dream_radar_model.dart';
import '../widgets/status_tag.dart';

class DreamProfessionPickerSheet extends StatefulWidget {
  final String selectedId;
  final ValueChanged<DreamProfession> onSelected;

  const DreamProfessionPickerSheet({
    super.key,
    required this.selectedId,
    required this.onSelected,
  });

  static Future<DreamProfession?> show(
    BuildContext context, {
    required String selectedId,
  }) {
    return showModalBottomSheet<DreamProfession>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DreamProfessionPickerSheet(
        selectedId: selectedId,
        onSelected: (prof) => Navigator.of(sheetContext).pop(prof),
      ),
    );
  }

  @override
  State<DreamProfessionPickerSheet> createState() =>
      _DreamProfessionPickerSheetState();
}

class _DreamProfessionPickerSheetState
    extends State<DreamProfessionPickerSheet> {
  String _cat = 'الكل';
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    const categories = [
      'الكل',
      'المجموعة الطبية',
      'الهندسة',
      'التقنية والعلوم',
      'القانون والإدارية',
      'التربية والإنسانية',
      'وظائف وتخصصات أخرى',
    ];
    final q = _query.trim().toLowerCase();
    final items = kIraqiDreamProfessions.where((p) {
      if (_cat != 'الكل' && p.category != _cat) return false;
      if (q.isEmpty) return true;
      return p.titlePrefix.toLowerCase().contains(q) ||
          p.professionName.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: c.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: c.line,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'اختر حلمك ولقبك المستقبلي (${kIraqiDreamProfessions.length} تخصص ووظيفة)',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: c.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'سيتم مناداتك بهذا اللقب داخل المنصة تحفيزاً لك نحو هدفك',
            style: TextStyle(fontSize: 12.5, color: c.muted),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث مثل: الطبيب، المهندس، المحامي، المبرمج...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: categories.map((cat) {
                final active = cat == _cat;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: active,
                    onSelected: (_) => setState(() => _cat = cat),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, idx) {
                final p = items[idx];
                final selected = p.id == widget.selectedId;
                return Card(
                  color: selected ? c.primarySoft : c.bg,
                  child: ListTile(
                    leading: Icon(p.icon, color: selected ? c.primary : c.gold),
                    title: Text(
                      '${p.titlePrefix} — ${p.professionName}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: c.text,
                      ),
                    ),
                    subtitle: Text(
                      p.category,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                    trailing: StatusTag(
                      p.titlePrefix,
                      tone: selected ? TagTone.green : TagTone.orange,
                    ),
                    onTap: () => widget.onSelected(p),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
