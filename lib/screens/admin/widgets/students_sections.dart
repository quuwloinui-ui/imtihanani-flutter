import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/user_model.dart';
import '../../../widgets/status_tag.dart';
import '../students_controller.dart';

class AddStudentSection extends StatelessWidget {
  const AddStudentSection({
    super.key,
    required this.colors,
    required this.controller,
    required this.nameCtrl,
    required this.provCtrl,
    required this.pphCtrl,
    required this.sphCtrl,
    required this.codeCtrl,
    required this.bulkCtrl,
    required this.onAddSingle,
    required this.onAddBulk,
  });

  final AppThemeColors colors;
  final StudentsController controller;
  final TextEditingController nameCtrl;
  final TextEditingController provCtrl;
  final TextEditingController pphCtrl;
  final TextEditingController sphCtrl;
  final TextEditingController codeCtrl;
  final TextEditingController bulkCtrl;
  final VoidCallback onAddSingle;
  final VoidCallback onAddBulk;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: const Text('إضافة طالب جديد',
            style: TextStyle(fontWeight: FontWeight.w700)),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        children: [
          TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'الاسم الكامل')),
          const SizedBox(height: 8),
          TextField(
              controller: provCtrl,
              decoration:
                  const InputDecoration(labelText: AppStrings.governorate)),
          const SizedBox(height: 8),
          TextField(
            controller: pphCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'رقم هاتف ولي الأمر'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: sphCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'رقم هاتف الطالب'),
          ),
          const SizedBox(height: 8),
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('المجموعات (يمكن اختيار أكثر من مجموعة)',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ),
          ...controller.groups.map((g) => CheckboxListTile(
                value: controller.selectedGroups.contains(g.id),
                title: Text(g.name),
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (v) =>
                    controller.toggleSelectedGroup(g.id, v == true),
              )),
          TextField(
            controller: codeCtrl,
            decoration: const InputDecoration(
                labelText: 'الكود (اختياري، يُنشأ تلقائياً)'),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: controller.adding ? null : onAddSingle,
            child: const Text(AppStrings.add),
          ),
          const Divider(height: 24),
          Text(
            'إضافة جماعية (سطر لكل طالب: الاسم، المحافظة، هاتف ولي الأمر، هاتف الطالب)',
            style: TextStyle(color: colors.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 6),
          TextField(controller: bulkCtrl, maxLines: 5),
          const SizedBox(height: 8),
          ElevatedButton(
              onPressed: onAddBulk, child: const Text('إنشاء الحسابات')),
          if (controller.bulkOutput.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.border),
              ),
              child: SelectableText(controller.bulkOutput),
            ),
            const SizedBox(height: 6),
            OutlinedButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: controller.bulkOutput));
                showAppToast(context, 'تم النسخ');
              },
              child: const Text('نسخ'),
            ),
          ],
        ],
      ),
    );
  }
}

class AddExistingStudentSection extends StatelessWidget {
  const AddExistingStudentSection({
    super.key,
    required this.colors,
    required this.controller,
    required this.findCtrl,
  });

  final AppThemeColors colors;
  final StudentsController controller;
  final TextEditingController findCtrl;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: const Text('إضافة طالب موجود إلى مجموعة',
            style: TextStyle(fontWeight: FontWeight.w700)),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        children: [
          Text(
            'ابحث عن طالب مسجّل مسبقاً (بالاسم أو الكود) لإضافته إلى مجموعة أخرى دون إنشاء حساب جديد.',
            style: TextStyle(color: colors.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: findCtrl,
                  decoration:
                      const InputDecoration(hintText: 'اسم الطالب أو كوده'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => controller.findExisting(findCtrl.text),
                child: const Text('بحث'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: controller.targetGroupId,
            decoration: const InputDecoration(labelText: 'أضفه إلى'),
            items: [
              const DropdownMenuItem(value: '', child: Text('اختر المجموعة')),
              ...controller.groups.map(
                  (g) => DropdownMenuItem(value: g.id, child: Text(g.name))),
            ],
            onChanged: (v) => controller.setTargetGroupId(v ?? ''),
          ),
          const SizedBox(height: 8),
          ...controller.foundStudents.map((u) => ListTile(
                title: Text(u.name),
                subtitle: Text(
                  '${u.code.toUpperCase()}${u.groups.isNotEmpty ? " · ${u.groups.join("، ")}" : " · بلا مجموعة"}',
                ),
                trailing: ElevatedButton(
                  onPressed: () => controller.addExistingToGroup(u.code),
                  child: const Text(AppStrings.add),
                ),
              )),
        ],
      ),
    );
  }
}

class StudentListTileCard extends StatelessWidget {
  const StudentListTileCard({
    super.key,
    required this.colors,
    required this.student,
    required this.groupNames,
    required this.canCap,
    required this.onTap,
    required this.onToggleLock,
  });

  final AppThemeColors colors;
  final UserModel student;
  final List<String> groupNames;
  final bool canCap;
  final VoidCallback? onTap;
  final VoidCallback onToggleLock;

  @override
  Widget build(BuildContext context) {
    final exp = Formatters.expiryText(student.exp);
    final subInfo = [
      if (student.prov.isNotEmpty) student.prov,
      if (exp.isNotEmpty) exp
    ].join(' · ');

    return Card(
      child: ListTile(
        onTap: onTap,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  student.code.toUpperCase(),
                  style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(student.name,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (subInfo.isNotEmpty)
              Text(subInfo,
                  style: TextStyle(color: colors.muted, fontSize: 12)),
            if (groupNames.isNotEmpty) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: groupNames.map((n) => StatusTag(n)).toList(),
              ),
            ],
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (canCap)
              SizedBox(
                height: 26,
                child: Switch(
                  value: !student.locked,
                  onChanged: (_) => onToggleLock(),
                ),
              ),
            Wrap(
              spacing: 4,
              children: [
                if (student.locked) const StatusTag('موقوف', tone: TagTone.red),
                StatusTag(
                  student.tg ? 'مربوط' : 'غير مربوط',
                  tone: student.tg ? TagTone.green : TagTone.neutral,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
