import 'package:flutter/material.dart';

import '../../components/skeleton.dart';
import '../../components/student_exam_card.dart';
import '../../components/student_notices.dart';
import '../../data/student_exam_repository.dart';
import '../../screens/stale_note.dart';
import '../../services/crm_session_guard.dart';
import '../../theme/vd_tokens.dart';
import 'student_exam_view_model.dart';
import 'widgets/exam_header.dart';
import 'widgets/exam_state_views.dart';

class ExamScreen extends StatefulWidget {
  /// Tests may inject a view model; otherwise the screen owns its own.
  final StudentExamViewModel? viewModel;
  const ExamScreen({super.key, this.viewModel});

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  late final StudentExamViewModel _vm;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _vm =
        widget.viewModel ?? StudentExamViewModel(const StudentExamRepository());
    _vm.addListener(_onChanged);
    _vm.load();
  }

  @override
  void dispose() {
    _vm.removeListener(_onChanged);
    if (_ownsViewModel) _vm.dispose();
    super.dispose();
  }

  // A 401 clears the session and returns to the login screen.
  void _onChanged() {
    final error = _vm.authError;
    if (error != null && mounted) handleCrmAuthError(context, error);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.vd.bg,
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) => Column(
            children: [
              ExamHeader(vm: _vm),
              if (_vm.staleAt != null) StaleNote(_vm.staleAt!),
              if (!_vm.loading && !_vm.switchingSemester)
                StudentNoticeList(
                  notices: _vm.notices,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                ),
              Expanded(child: _content(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    if (_vm.loading || _vm.switchingSemester) {
      return skeletonList(accentColor: context.vd.primary);
    }
    if (_vm.error != null) {
      return ExamErrorView(message: _vm.error!, onRetry: _vm.load);
    }
    final exams = _vm.exams;
    if (exams.isEmpty) return ExamEmptyView(onRefresh: _vm.load);
    return RefreshIndicator(
      color: context.vd.primary,
      onRefresh: _vm.refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: exams.length,
        itemBuilder: (context, i) => StudentExamCard(exam: exams[i]),
      ),
    );
  }
}
