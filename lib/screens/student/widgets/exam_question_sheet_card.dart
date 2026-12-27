import 'package:material_ui/material_ui.dart';
import '../../../widgets/status_tag.dart';

/// ورقة الأسئلة القابلة للطي (صور الأسئلة)
class ExamQuestionSheetCard extends StatelessWidget {
  final List<String> images;
  final ValueChanged<int> onOpen;
  const ExamQuestionSheetCard(
      {super.key, required this.images, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        initiallyExpanded: true,
        title: const Text('ورقة الأسئلة',
            style: TextStyle(fontWeight: FontWeight.w700)),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          for (int i = 0; i < images.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: GestureDetector(
                onTap: () => onOpen(i),
                child: AuthImage(
                  apiPath: 'pic?id=${images[i]}',
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
