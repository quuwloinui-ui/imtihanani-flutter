import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_provider.dart';
import 'status_tag.dart';

class ThemeMixerSheet extends StatefulWidget {
  const ThemeMixerSheet({super.key});

  @override
  State<ThemeMixerSheet> createState() => _ThemeMixerSheetState();
}

class _ThemeMixerSheetState extends State<ThemeMixerSheet> {
  Color _thA = const Color(0xFF2563EB);
  Color _thB = const Color(0xFF16A34A);
  double _thT = 0.5;

  Color _inkA = const Color(0xFF2563EB);
  Color _inkB = const Color(0xFF16A34A);
  double _inkT = 0.5;

  static const _paletteSwatches = [
    Color(0xFF4338CA),
    Color(0xFF2563EB),
    Color(0xFF16A34A),
    Color(0xFFE11D48),
    Color(0xFFD97706),
    Color(0xFF0A766F),
    Color(0xFF7C3AED),
    Color(0xFF111827),
  ];

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final c = themeProv.colors(context);
    final defHex = AppTheme.colorToHex(AppTheme.defaultPrimary).toLowerCase();
    final curThHex =
        themeProv.themeHex.isEmpty ? defHex : themeProv.themeHex.toLowerCase();

    final thPresets = [
      (AppTheme.defaultPrimary, 'الافتراضي'),
      (const Color(0xFF2563EB), 'حبر أزرق'),
      (const Color(0xFF16A34A), 'حبر أخضر'),
    ];
    final hasCustomTh = !thPresets
        .any((p) => AppTheme.colorToHex(p.$1).toLowerCase() == curThHex);

    final curInkHex = themeProv.inkHex.toLowerCase();
    final hasCustomInk = !AppConstants.defaultInkColors
        .any((col) => AppTheme.colorToHex(col).toLowerCase() == curInkHex);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        initialChildSize: 0.82,
        maxChildSize: 0.94,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollCtrl) => Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('🎨 الألوان',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: c.text)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // بطاقة المظهر
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('🎨 المظهر',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: c.text)),
                      const SizedBox(height: 10),
                      Text('وضع الشاشة',
                          style: TextStyle(fontSize: 13, color: c.muted)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (final item in [
                            ('auto', 'تلقائي'),
                            ('light', 'فاتح'),
                            ('dark', 'داكن'),
                          ])
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
                              child: ChoiceChip(
                                label: Text(item.$2),
                                selected: themeProv.mode == item.$1,
                                onSelected: (_) => themeProv.setMode(item.$1),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text('لون الثيم',
                          style: TextStyle(fontSize: 13, color: c.muted)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ...thPresets.map((p) {
                            final hex = AppTheme.colorToHex(p.$1).toLowerCase();
                            return _ColorChip(
                              color: p.$1,
                              label: p.$2,
                              selected: curThHex == hex,
                              onTap: () => themeProv.setThemeColor(hex),
                            );
                          }),
                          if (hasCustomTh)
                            _ColorChip(
                              color: AppTheme.hexToColor(curThHex),
                              label: 'لوني',
                              selected: true,
                              onTap: () {},
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildMixer(
                        c: c,
                        a: _thA,
                        b: _thB,
                        t: _thT,
                        onA: (v) => setState(() => _thA = v),
                        onB: (v) => setState(() => _thB = v),
                        onT: (v) => setState(() => _thT = v),
                        onApply: (hex) {
                          themeProv.setThemeColor(hex);
                          showAppToast(context, 'تم تطبيق اللون');
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // بطاقة لون الحبر
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('✒️ لون الحبر',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: c.text)),
                      const SizedBox(height: 4),
                      Text(
                        'لون القلم الذي تكتب به على أوراق الامتحان. اختر لوناً جاهزاً أو ادمج لونين للحصول على لون يعجبك.',
                        style: TextStyle(fontSize: 13, color: c.muted),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (int i = 0;
                              i < AppConstants.defaultInkColors.length;
                              i++)
                            _ColorChip(
                              color: AppConstants.defaultInkColors[i],
                              label: AppConstants.defaultInkNames[i],
                              selected: curInkHex ==
                                  AppTheme.colorToHex(
                                          AppConstants.defaultInkColors[i])
                                      .toLowerCase(),
                              onTap: () {
                                themeProv.setInkColor(
                                  AppTheme.colorToHex(
                                      AppConstants.defaultInkColors[i]),
                                );
                                showAppToast(context, 'تم حفظ لون الحبر');
                              },
                            ),
                          if (hasCustomInk)
                            _ColorChip(
                              color: themeProv.inkColor,
                              label: 'لوني',
                              selected: true,
                              onTap: () {},
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildMixer(
                        c: c,
                        a: _inkA,
                        b: _inkB,
                        t: _inkT,
                        onA: (v) => setState(() => _inkA = v),
                        onB: (v) => setState(() => _inkB = v),
                        onT: (v) => setState(() => _inkT = v),
                        onApply: (hex) {
                          themeProv.setInkColor(hex);
                          showAppToast(context, 'تم حفظ لون الحبر');
                        },
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () {
                          themeProv.resetColors();
                          showAppToast(context, 'تمت إعادة الألوان الافتراضية');
                        },
                        child: const Text('إعادة الألوان الافتراضية'),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'تُحفظ إعداداتك في حسابك وتنتقل معك بين أجهزتك.',
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMixer({
    required AppThemeColors c,
    required Color a,
    required Color b,
    required double t,
    required ValueChanged<Color> onA,
    required ValueChanged<Color> onB,
    required ValueChanged<double> onT,
    required ValueChanged<String> onApply,
  }) {
    final mixed = AppTheme.mixColor(a, b, t);
    final hex = AppTheme.colorToHex(mixed);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('دمج لونين للحصول على لونك',
            style: TextStyle(fontSize: 13, color: c.muted)),
        const SizedBox(height: 6),
        Row(
          children: [
            _buildColorPickerBox(color: a, onPicked: onA),
            Expanded(
              child: Slider(
                value: t,
                min: 0,
                max: 1,
                onChanged: onT,
              ),
            ),
            _buildColorPickerBox(color: b, onPicked: onB),
          ],
        ),
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: mixed,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.border),
              ),
            ),
            const SizedBox(width: 10),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(hex,
                  style:
                      TextStyle(fontWeight: FontWeight.w700, color: c.primary)),
            ),
            const Spacer(),
            ElevatedButton(
              onPressed: () => onApply(hex),
              child: const Text('تطبيق'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildColorPickerBox(
      {required Color color, required ValueChanged<Color> onPicked}) {
    return GestureDetector(
      onTap: () async {
        final chosen = await showDialog<Color>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('اختر لوناً'),
            content: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _paletteSwatches
                  .map((col) => GestureDetector(
                        onTap: () => Navigator.pop(ctx, col),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: col,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.black26),
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ),
        );
        if (!mounted) return;
        if (chosen != null) onPicked(chosen);
      },
      child: Container(
        width: 44,
        height: 38,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.black26),
        ),
      ),
    );
  }
}

class _ColorChip extends StatelessWidget {
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ColorChip({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? c.primarySoft : c.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? c.primary : c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: c.border),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? c.primary : c.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
