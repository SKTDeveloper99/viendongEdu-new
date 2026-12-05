import '../../services/crm_api_service.dart';

/// Refuses a roster that is not the session the teacher opened (wrong key,
/// wrong head count, missing or duplicate student ids). Throws
/// [EmsException] with the Vietnamese sentence the screen shows.
void validateRoster(EmsRoster r, EmsSession session) {
  if (r.sessionKey.trim().isEmpty || r.sessionKey != session.sessionKey) {
    throw EmsException(
      'EMS trả về một buổi học khác. Chưa mở danh sách; vui lòng tải lại lịch.',
    );
  }
  if (session.rosterSize > 0 && r.students.length != session.rosterSize) {
    throw EmsException(
      'Sĩ số EMS không khớp buổi đã chọn '
      '(${r.students.length}/${session.rosterSize}). '
      'Chưa mở danh sách; vui lòng tải lại lịch.',
    );
  }
  final seenMssv = <String>{};
  if (r.students.any((student) {
    final mssv = student.mssv.trim();
    final name = student.fullName.trim();
    return mssv.isEmpty || name.isEmpty || !seenMssv.add(mssv);
  })) {
    throw EmsException(
      'Danh sách EMS thiếu tên/mã học viên hoặc có mã bị trùng. '
      'Chưa mở danh sách; vui lòng tải lại lịch.',
    );
  }
}
