// lib/screens/ems_attendance_student_screen.dart
//
// Điểm danh của chính học viên — nguồn dữ liệu điểm danh chính thức.
//
// Khác màn hình "Lớp môn học" (đọc thẳng IMS): đây là bản ghi của EMS, nơi
// mỗi buổi chỉ có ĐÚNG MỘT dòng. Trong IMS một buổi có thể tồn tại hai dòng
// mâu thuẫn nhau — có mặt và vắng cùng lúc — và bản hiển thị đếm cả hai.
//
// Buổi chưa được thầy/cô ghi KHÔNG BAO GIỜ là vắng: hôm nay là "chờ giảng
// viên", ngày sau là "sắp tới", ngày đã qua là "chưa có dữ liệu"
// (lib/core/schedule/unmarked_session.dart).

import '../components/skeleton.dart';
import '../core/schedule/unmarked_session.dart';
import '../components/student_notices.dart';
import '../models/student_notice.dart';
import 'package:flutter/material.dart';
import '../services/ems_api_service.dart';
import '../services/crm_session_guard.dart';
import '../data/api/attendance_api.dart';
import '../theme/vd_tokens.dart';
import '../core/school_calendar.dart';

class EmsAttendanceStudentScreen extends StatefulWidget {
  /// Test clock; production uses the phone clock.
  final DateTime Function()? now;
  const EmsAttendanceStudentScreen({super.key, this.now});

  @override
  State<EmsAttendanceStudentScreen> createState() =>
      _EmsAttendanceStudentScreenState();
}

class _EmsAttendanceStudentScreenState
    extends State<EmsAttendanceStudentScreen> {
  bool _loading = true;
  String? _error;
  List<EmsStudentMark> _marks = const [];
  List<StudentNotice> _notices = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool background = false}) async {
    if (!background) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final r = await AttendanceApi.myAttendanceView();
      if (!mounted) return;
      setState(() {
        _marks = r.marks;
        _notices = r.notices;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (await handleCrmAuthError(context, e)) return;
      if (!background) {
        setState(() {
          _marks = const [];
          _notices = const [];
          _error = crmErrorMessage(e);
          _loading = false;
        });
      }
    }
  }

  int get _present => _marks.where((m) => m.status == 'present').length;
  int get _absent => _marks.where((m) => m.status == 'absent').length;
  DateTime _now() => widget.now?.call() ?? SchoolCalendar().now;

  UnmarkedSession? _unmarked(EmsStudentMark m) {
    if (const {'present', 'late', 'absent', 'excused'}.contains(m.status)) {
      return null;
    }
    final day = sessionDay(m.sessionDate);
    return day == null
        ? UnmarkedSession.noData
        : unmarkedSessionOn(day, _now());
  }

  int _count(UnmarkedSession kind) =>
      _marks.where((m) => _unmarked(m) == kind).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.vd.bg,
      appBar: AppBar(
        backgroundColor: context.vd.primary,
        foregroundColor: context.vd.onPrimary,
        title: const Text('Điểm danh'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return skeletonList(accentColor: context.vd.primary);
    if (_error != null) {
      return _center(
        Icons.cloud_off,
        'Không tải được dữ liệu',
        _error!,
        onRetry: _load,
      );
    }
    final notices = StudentNoticeList(
      notices: _notices,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
    );
    if (_marks.isEmpty) {
      return Column(
        children: [
          notices,
          Expanded(child: _emptyState()),
        ],
      );
    }
    return RefreshIndicator(
      color: context.vd.primary,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          StudentNoticeList(notices: _notices),
          _summary(),
          const SizedBox(height: 12),
          for (final m in _marks) ...[_row(m), const SizedBox(height: 6)],
        ],
      ),
    );
  }

  Widget _emptyState() => _center(
    Icons.inbox_outlined,
    'Chưa có buổi nào được ghi',
    'Chưa có lịch hoặc kết quả điểm danh. Nếu đã quẹt cổng, bằng chứng '
        'vào trường sẽ hiện ngay khi thiết bị đồng bộ.',
  );

  Widget _summary() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.vd.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _stat('Có mặt', _present, context.vd.success),
          _stat('Vắng', _absent, context.vd.danger),
          _stat(
            'Chờ giảng viên',
            _count(UnmarkedSession.awaiting),
            context.vd.primary,
          ),
          if (_count(UnmarkedSession.noData) > 0)
            _stat(
              'Chưa có dữ liệu',
              _count(UnmarkedSession.noData),
              context.vd.inkMuted,
            ),
        ],
      ),
    );
  }

  Widget _stat(String label, int n, Color c) => Expanded(
    child: Column(
      children: [
        Text(
          '$n',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: c),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: context.vd.inkMuted),
        ),
      ],
    ),
  );

  Widget _row(EmsStudentMark m) {
    final (label, color) = switch (m.status) {
      'present' => ('Có mặt', context.vd.success),
      'late' => ('Đi muộn', context.vd.warning),
      'absent' => ('Vắng', context.vd.danger),
      'excused' => ('Vắng có phép', context.vd.info),
      _ => switch (_unmarked(m)) {
        UnmarkedSession.upcoming => ('Sắp tới', context.vd.inkMuted),
        UnmarkedSession.noData => ('Chưa có dữ liệu', context.vd.inkMuted),
        _ => ('Chờ giảng viên xác nhận', context.vd.inkMuted),
      },
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.vd.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 54,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.subjectName?.isNotEmpty == true
                      ? m.subjectName!
                      : (m.sectionCode ?? 'Buổi học'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  '${m.sessionDateVN}'
                  '${m.startTime == null ? '' : ' • ${m.startTime}-${m.endTime ?? ''}'}'
                  ' • $label',
                  style: TextStyle(fontSize: 12, color: color),
                ),
                if (m.arrivedAt != null)
                  Text(
                    'Đã vào trường lúc ${_hhmm(m.arrivedAt!)}'
                    '${m.arrivalOnTime == true ? ' • trước giờ học' : ''}',
                    style: TextStyle(fontSize: 11, color: context.vd.success),
                  ),
                if (m.note?.isNotEmpty == true)
                  Text(
                    'Ghi chú: ${m.note}',
                    style: TextStyle(fontSize: 11, color: context.vd.inkMuted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _hhmm(DateTime d) {
    final school = d.toUtc().add(const Duration(hours: 7));
    return '${school.hour.toString().padLeft(2, '0')}:'
        '${school.minute.toString().padLeft(2, '0')}';
  }

  Widget _center(
    IconData icon,
    String title,
    String detail, {
    VoidCallback? onRetry,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: context.vd.inkFaint),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: context.vd.inkMuted),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onRetry, child: const Text('Thử lại')),
            ],
          ],
        ),
      ),
    );
  }
}
