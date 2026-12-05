import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/teacher_attendance_repository.dart';
import '../../services/crm_api_service.dart';
import '../teaching_report/teaching_report_flow.dart';
import 'attendance_outbox.dart';
import 'roster_view_model.dart';
import 'save_status.dart';
import 'widgets/absence_check_dialog.dart';
import 'widgets/attendance_message.dart';
import 'widgets/reasons_dialog.dart';
import 'widgets/roster_bottom_bar.dart';
import 'widgets/roster_quick_actions.dart';
import 'widgets/student_detail_sheet.dart';
import 'widgets/student_row.dart';
import 'widgets/unmarked_confirm_dialog.dart';
import '../../components/saved_stamp.dart';
import '../../theme/vd_tokens.dart';
import '../../components/vd_loader.dart';

/// Roster of one session. Layout, dialogs and snackbars only; the marks, the
/// offline draft and the save flow live in [RosterViewModel].
class TeacherRosterScreen extends StatefulWidget {
  final TeacherAttendanceRepository repository;
  final EmsSession session;
  const TeacherRosterScreen({
    super.key,
    required this.repository,
    required this.session,
  });

  @override
  State<TeacherRosterScreen> createState() => _TeacherRosterScreenState();
}

class _TeacherRosterScreenState extends State<TeacherRosterScreen> {
  late final RosterViewModel _vm = RosterViewModel(
    widget.repository,
    widget.session,
    outbox: AttendanceOutbox.instance,
  );

  bool _absencesChecked = false;
  late final RosterPrompts _prompts = RosterPrompts(
    // Once per opened roster, so a teacher fixing marks is not asked again.
    confirmAbsences: (absent, other) async => _absencesChecked =
        _absencesChecked ||
        await showAbsenceCheckDialog(context, absent: absent, other: other),
    confirmUnmarked: (undecided, chosen) => showUnmarkedConfirmDialog(
      context,
      undecided: undecided,
      chosen: chosen,
    ),
    askReasons: (people, initial, nameOf) => showReasonsDialog(
      context,
      people: people,
      initial: initial,
      nameOf: nameOf,
    ),
    askOtherReasons: (people, initial, nameOf) => showReasonsDialog(
      context,
      people: people,
      initial: initial,
      nameOf: nameOf,
      intro: otherIntro,
    ),
    toast: _toast,
  );

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  void _toast(String msg, {bool good = false}) {
    if (!mounted) return;
    if (good) HapticFeedback.mediumImpact(); // only the successful-save toast
    // The newest message replaces the old one: a queued "CHƯA LƯU" must
    // never sit in front of the "Đã lưu" that came after it.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: good ? context.vd.success : null,
        ),
      );
  }

  /// T-28: once the marks are stored (or queued offline), ask for the
  /// session's teaching report in the same visit.
  Future<void> _saveThenReport() async {
    await _vm.save(_prompts);
    if (!mounted) return;
    if (_vm.saveStatus == RosterSaveStatus.saved || _vm.queued) {
      await offerTeachingReport(context, widget.session);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => UnsavedGuard(
        dirty: _vm.stamp.state.isDirty,
        child: Scaffold(
          backgroundColor: context.vd.bg,
          appBar: AppBar(
            backgroundColor: context.vd.primary,
            foregroundColor: context.vd.onPrimary,
            title: Text(
              widget.session.subjectName?.isNotEmpty == true
                  ? widget.session.subjectName!
                  : widget.session.sectionCode,
              style: const TextStyle(fontSize: 16),
            ),
            actions: [
              IconButton(
                tooltip: _vm.sortAz ? 'Thứ tự danh sách lớp' : 'Xếp tên A–Z',
                onPressed: _vm.toggleSort,
                icon: Icon(
                  Icons.sort_by_alpha,
                  color: _vm.sortAz
                      ? context.vd.onPrimary
                      : context.vd.onPrimary.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          body: _buildBody(),
          bottomNavigationBar: _vm.loading || _vm.error != null
              ? null
              : RosterBottomBar(
                  queued: _vm.queued,
                  needsReasonCount: _vm.needsReason?.length,
                  presentCount: _vm.presentCount,
                  lateCount: _vm.lateCount,
                  excusedCount: _vm.excusedCount,
                  absentCount: _vm.absentCount,
                  unmarkedCount: _vm.unmarkedCount,
                  saving: _vm.saving,
                  onSave: _saveThenReport,
                  saveStatus: _vm.saveStatus,
                  savedAt: _vm.savedAt,
                  stamp: _vm.stamp.state,
                ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_vm.loading) return const Center(child: VdLoader());
    final error = _vm.error;
    if (error != null) {
      return AttendanceMessage(
        icon: Icons.cloud_off,
        title: 'Không tải được danh sách lớp',
        detail: error,
        onRetry: _vm.load,
      );
    }
    final students = _vm.students;
    final visible = _vm.visibleStudents;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      itemCount: students.length + 1 + (_vm.offlineBanner == null ? 0 : 1),
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (_, i) {
        final banner = _vm.offlineBanner;
        if (banner != null && i == 0) {
          return Material(
            color: context.vd.warningSoft,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.cloud_off, color: context.vd.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      banner,
                      style: TextStyle(color: context.vd.warning),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        final contentIndex = i - (banner == null ? 0 : 1);
        return contentIndex == 0
            ? RosterQuickActions(
                needsReview: _vm.needsReview,
                scanSyncedAt: _vm.scanSyncedAt,
                scannedCount: _vm.scannedCount,
                unscannedCount: _vm.unscannedCount,
                rosterSize: students.length,
                scansPending: _vm.scansPending,
                allPresent: _vm.allPresent,
                onMarkScannedPresent: _vm.markScannedPresent,
                onMarkAllPresent: _vm.markAllPresent,
                onResetToScanned: _vm.resetToScanned,
              )
            : _row(visible[contentIndex - 1]);
      },
    );
  }

  Widget _row(EmsRosterStudent s) => StudentRow(
    student: s,
    mark: _vm.markOf(s.mssv),
    onSelect: (status) => _vm.select(s.mssv, status),
    onOpenDetail: () => showStudentDetailSheet(
      context,
      student: s,
      mark: _vm.markOf(s.mssv),
      scanSyncedAt: _vm.scanSyncedAt,
    ),
  );
}
