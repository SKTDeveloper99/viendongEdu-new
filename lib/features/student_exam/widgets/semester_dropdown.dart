import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../student_exam_view_model.dart';

const String examAllLabel = 'Tất cả các học kỳ';

/// Semester pill in the header; '' means "Tất cả các học kỳ".
class SemesterDropdown extends StatelessWidget {
  final List<ExamSemester> semesters;
  final String selected;
  final ValueChanged<String> onChanged;
  const SemesterDropdown({
    super.key,
    required this.semesters,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    TextStyle chosen() => TextStyle(
      color: context.vd.primary,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );
    return Container(
      padding: const EdgeInsets.only(left: 14, right: 6, top: 6, bottom: 6),
      decoration: BoxDecoration(
        color: context.vd.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: context.vd.shadow,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selected,
          dropdownColor: context.vd.surface,
          borderRadius: BorderRadius.circular(14),
          iconEnabledColor: context.vd.primary,
          icon: const Icon(Icons.expand_more_rounded, size: 20),
          isDense: true,
          style: TextStyle(
            color: context.vd.ink,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          selectedItemBuilder: (_) => [
            Center(child: Text(examAllLabel, style: chosen())),
            ...semesters.map(
              (s) => Center(child: Text(s.hkten, style: chosen())),
            ),
          ],
          items: [
            const DropdownMenuItem(value: '', child: Text(examAllLabel)),
            ...semesters.map(
              (s) => DropdownMenuItem(value: s.hkma, child: Text(s.hkten)),
            ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}
