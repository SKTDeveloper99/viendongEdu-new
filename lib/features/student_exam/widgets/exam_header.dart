import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../student_exam_view_model.dart';
import 'semester_dropdown.dart';

class ExamHeader extends StatelessWidget {
  final StudentExamViewModel vm;
  const ExamHeader({super.key, required this.vm});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 48, 16, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [context.vd.primary, context.vd.primaryGlow],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Icon(
                  Icons.arrow_back_ios,
                  color: context.vd.onPrimary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Lịch thi',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: context.vd.onPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const SizedBox(height: 16),
          if (!vm.loading && vm.semesters.isNotEmpty)
            SemesterDropdown(
              semesters: vm.semesters,
              selected: vm.selectedHkma,
              onChanged: vm.select,
            ),
        ],
      ),
    );
  }
}
