import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/app_log.dart';
import '../../core/utils/image_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dream_radar_provider.dart';
import '../../widgets/dream_profession_picker.dart';
import '../../widgets/status_tag.dart';

class BuiltInAvatar {
  final String id;
  final IconData icon;
  final Color bg;
  final String label;
  const BuiltInAvatar(this.id, this.icon, this.bg, this.label);
}

const kBuiltInAvatars = [
  BuiltInAvatar('av_1', Icons.school_rounded, Color(0xFF094D3E), 'خريج'),
  BuiltInAvatar('av_2', Icons.auto_stories_rounded, Color(0xFF0F766E), 'باحث'),
  BuiltInAvatar('av_3', Icons.science_rounded, Color(0xFF0284C7), 'عالم'),
  BuiltInAvatar('av_4', Icons.calculate_rounded, Color(0xFF6D28D9), 'رياضيات'),
  BuiltInAvatar('av_5', Icons.emoji_events_rounded, Color(0xFFC58F36), 'متفوق'),
  BuiltInAvatar('av_6', Icons.bolt_rounded, Color(0xFF059669), 'فيزياء'),
  BuiltInAvatar('av_7', Icons.biotech_rounded, Color(0xFFBE185D), 'أحياء'),
  BuiltInAvatar('av_8', Icons.psychology_rounded, Color(0xFF1E293B), 'مفكر'),
];

class UserAvatarBadge extends StatelessWidget {
  final String name;
  final String avatar;
  final double size;
  final double radius;

  const UserAvatarBadge({
    super.key,
    required this.name,
    required this.avatar,
    this.size = 48,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    if (avatar.startsWith('data:image')) {
      try {
        final b64 = avatar.split(',').last;
        final bytes = base64Decode(b64);
        return ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Image.memory(
            bytes,
            cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
            width: size,
            height: size,
            fit: BoxFit.cover,
          ),
        );
      } catch (e, st) {
        AppLog.error('profile_setup.avatar_decode', e, st);
      }
    }

    final preset = kBuiltInAvatars.where((a) => a.id == avatar).firstOrNull;
    if (preset != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [preset.bg, preset.bg.withValues(alpha: 0.78)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: c.surface, width: 1.5),
        ),
        alignment: Alignment.center,
        child: Icon(preset.icon, color: Colors.white, size: size * 0.52),
      );
    }

    final initial = name.trim().isNotEmpty ? name.trim().characters.first : '؟';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [c.primary, c.accent]),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.surface, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class ProfileSetupSheet extends StatefulWidget {
  final bool mandatory;
  const ProfileSetupSheet({super.key, this.mandatory = false});

  static Future<void> show(BuildContext context, {bool mandatory = false}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: !mandatory,
      enableDrag: !mandatory,
      backgroundColor: Colors.transparent,
      builder: (_) => ProfileSetupSheet(mandatory: mandatory),
    );
  }

  @override
  State<ProfileSetupSheet> createState() => _ProfileSetupSheetState();
}

class _ProfileSetupSheetState extends State<ProfileSetupSheet> {
  final _studentPhone = TextEditingController();
  final _parentPhone = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _picker = ImagePicker();
  String _prov = AppConstants.iraqiGovernorates.first;
  String _avatar = 'av_1';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    if (user != null) {
      _studentPhone.text = user.sph;
      _parentPhone.text = user.pph;
      if (user.name.isNotEmpty) {
        _nameCtrl.text = user.name;
      }
      if (user.prov.isNotEmpty &&
          AppConstants.iraqiGovernorates.contains(user.prov)) {
        _prov = user.prov;
      }
      if (user.avatar.isNotEmpty) {
        _avatar = user.avatar;
      }
    }
  }

  @override
  void dispose() {
    _studentPhone.dispose();
    _parentPhone.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 768,
        maxHeight: 768,
      );
      if (file == null || !mounted) return;
      final raw = await file.readAsBytes();
      final b64 = await compute(ImageHelper.compressAvatarBase64, raw);
      if (!mounted) return;
      setState(() {
        _avatar = 'data:image/jpeg;base64,$b64';
      });
    } catch (e) {
      if (mounted) showAppToast(context, 'تعذّر اختيار الصورة', isError: true);
    }
  }

  String _phone(String value) => value
      .trim()
      .replaceAllMapped(
        RegExp('[٠-٩۰-۹]'),
        (m) => (m[0]!.codeUnitAt(0) % 16).toString(),
      )
      .replaceAll(RegExp(r'[\s()-]'), '');
  Future<void> _save() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      setState(
        () => _error = 'يرجى إدخال اسمك أو اسمك المستعار (حرفين على الأقل)',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().updateProfile(
        name: name,
        prov: _prov,
        avatar: _avatar,
        sph: _phone(_studentPhone.text),
        pph: _phone(_parentPhone.text),
      );
      if (mounted) {
        showAppToast(context, 'تم حفظ ملفك الشخصي بنجاح ✓');
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: EdgeInsets.only(top: 48, bottom: bottomInset),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: c.border),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'إعداد بروفايلك الشخصي',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                  ),
                  if (!widget.mandatory)
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
              Text(
                'أدخل اسمك الحقيقي أو اسمك المستعار الذي تحب أن يظهر في التطبيق، واختر صورتك أو أفاتاراً يمثلك.',
                style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.45),
              ),
              const SizedBox(height: 16),
              Center(
                child: Column(
                  children: [
                    UserAvatarBadge(
                      name: _nameCtrl.text,
                      avatar: _avatar,
                      size: 82,
                      radius: 26,
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _pickPhoto,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('إرفاق صورة من المعرض'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'أو اختر أفاتاراً جاهزاً:',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.muted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kBuiltInAvatars.map((av) {
                  final selected = _avatar == av.id;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _avatar = av.id),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: av.bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? c.gold : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: Icon(av.icon, color: Colors.white, size: 26),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'الاسم أو الاسم المستعار',
                  hintText: 'مثال: مصطفى أو بطل السادس',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 12),
              for (final item in [
                (_studentPhone, 'رقم هاتف الطالب'),
                (_parentPhone, 'رقم هاتف ولي الأمر'),
              ]) ...[
                TextField(
                  controller: item.$1,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: item.$2,
                    prefixIcon: const Icon(Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<String>(
                initialValue: _prov,
                decoration: const InputDecoration(
                  labelText: 'المحافظة',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
                items: AppConstants.iraqiGovernorates
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _prov = v);
                },
              ),
              Builder(
                builder: (ctx) {
                  DreamRadarProvider? radar;
                  try {
                    radar = ctx.watch<DreamRadarProvider>();
                  } catch (_) {
                    radar = null;
                  }
                  if (radar == null) return const SizedBox.shrink();
                  final prof = radar.selectedProfession;
                  return Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final picked = await DreamProfessionPickerSheet.show(
                          ctx,
                          selectedId: prof.id,
                        );
                        if (picked != null) {
                          await radar!.selectProfession(picked.id);
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'حلمك ولقبك المستقبلي',
                          prefixIcon: Icon(Icons.auto_awesome_rounded),
                          suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                        ),
                        child: Text(
                          '${prof.titlePrefix} — ${prof.professionName}',
                          style: TextStyle(
                            color: c.text,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(
                    color: c.error,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline_rounded),
                label: const Text('حفظ البروفايل والمتابعة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
