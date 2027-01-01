import '../core/school_calendar.dart';
import '../data/api/teacher_students_api.dart';
import 'crm_api_service.dart';
import '../core/default_semester.dart';
import 'offline_snapshot.dart';
import '../models/crm_teacher_profile.dart';
import '../models/crm_teacher_class.dart';
import '../models/teacher_care_student.dart';

/// Lời gọi CRM cho các màn hình giáo viên (trừ điểm danh EMS — đã có sẵn
/// trong [CrmApiService]). Thay cho `ApiService` (IMS) cho toàn bộ slice
/// giáo viên: `gv_home_screen`, `gv_schedule_screen`, `gv_lophoc_screen`,
/// `gv_quanly_lop_screen`, `gv_lichthi_screen`.
///
/// Mọi endpoint dưới đây sống ở `routes/portals/teacher-portal.js` (CRM,
/// `crm-clean` repo) — xem `docs/ims_to_crm_teacher_map.md` cho bảng đối
/// chiếu đầy đủ IMS → CRM. Đi qua [CrmApiService.send] để dùng chung xử lý
/// lỗi/timeout/401 với phần còn lại của app — KHÔNG tự viết http client
/// riêng.
class CrmTeacherApi {
  /// `GET /api/teacher/me`.
  static Future<CrmTeacherProfile> me() async {
    final body = await CrmApiService.sendMap('GET', '/teacher/me');
    final t = CrmApiService.parse(() => (body['teacher'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{});
    return CrmApiService.parse(() => CrmTeacherProfile.fromJson(t));
  }

  /// `GET /api/teacher/me/overview?semester=`. Một lời gọi cho hồ sơ + lịch
  /// dạy hôm nay + tóm tắt học kỳ — dùng cho `gv_home_screen`.
  static Future<CrmTeacherOverview> overview({String? semester}) async {
    final body = await CrmApiService.sendMap(
      'GET',
      '/teacher/me/overview',
      query: (semester == null || semester.isEmpty)
          ? null
          : {'semester': semester},
    );
    return CrmApiService.parse(() => CrmTeacherOverview.fromJson(body));
  }

  static Future<({CrmTeacherOverview data, DateTime savedAt, bool fresh})>
  overviewCached({
    String? semester,
    void Function(CrmTeacherOverview o, DateTime savedAt)? onStored,
  }) async {
    final r = await CrmApiService.sendCached(
      '/teacher/me/overview',
      validate: (d) =>
          CrmApiService.parse(() => CrmTeacherOverview.fromJson(d)),
      query: (semester == null || semester.isEmpty)
          ? null
          : {'semester': semester},
      onStored: onStored == null
          ? null
          : (d, at) => onStored(
              CrmApiService.parse(() => CrmTeacherOverview.fromJson(d)),
              at,
            ),
    );
    final data = CrmApiService.parse(() => CrmTeacherOverview.fromJson(r.data));
    final cur = data.currentSemester;
    if (cur != null && cur.isNotEmpty) {
      await OfflineSnapshot.save(_currentSemesterKey, cur);
    }
    return (data: data, savedAt: r.savedAt, fresh: r.fresh);
  }

  /// The ONE default-semester choice for teacher screens: `current_semester`
  /// of the cached overview, else the newest semester already started, else
  /// the first item (see `pickDefaultSemester`).
  static Future<T?> defaultSemester<T>(
    List<T> items,
    String Function(T) code,
    String? Function(T) startRaw,
  ) async => pickDefaultSemester(
    items,
    codeOf: code,
    startOf: (s) => parseSemesterDate(startRaw(s)),
    currentCode: await cachedCurrentSemester(),
  );

  static const _currentSemesterKey = 'teacher_current_semester';

  /// `current_semester` of the last overview this account loaded (any age),
  /// or null. Screens use it to pick their default semester without a new
  /// network call.
  static Future<String?> cachedCurrentSemester() async {
    final v = await OfflineSnapshot.load(_currentSemesterKey);
    final d = v?.data;
    return d is String && d.isNotEmpty ? d : null;
  }

  static Future<({CrmTeacherOverview overview, DateTime savedAt})?>
  cachedOverview({SchoolCalendar? calendar}) async {
    final cached = await OfflineSnapshot.load('teacher_overview');
    final data = cached?.data;
    if (cached == null || data is! Map<String, dynamic>) return null;
    final today = (calendar ?? SchoolCalendar()).today;
    final savedSchoolDay = SchoolCalendar(clock: () => cached.savedAt).today;
    if (savedSchoolDay.year != today.year ||
        savedSchoolDay.month != today.month ||
        savedSchoolDay.day != today.day) {
      return null;
    }
    return (
      overview: CrmApiService.parse(() => CrmTeacherOverview.fromJson(data)),
      savedAt: cached.savedAt,
    );
  }

  /// `GET /api/teacher/me/semesters`. Mirror của IMS `GET /hocky`: mảng trần
  /// (`res.json(rows)`, KHÔNG bọc trong `{data: ...}`). [CrmApiService.send]
  /// trả `dynamic` (Map hoặc List) nên dùng thẳng được ở đây, không cần
  /// client HTTP riêng nữa.
  static Future<List<CrmSemester>> semesters() async {
    final body = await CrmApiService.send('GET', '/teacher/me/semesters');
    if (body is! List) {
      throw EmsException('Máy chủ trả về dữ liệu không đọc được.');
    }
    return body
        .whereType<Map<String, dynamic>>()
        .map((row) => CrmApiService.parse(() => CrmSemester.fromJson(row)))
        .toList();
  }

  /// `GET /api/teacher/me/schedule?date=YYYY-MM-DD`.
  static Future<List<CrmScheduleSlot>> scheduleForDate(String date) async {
    final body = await CrmApiService.sendMap(
      'GET',
      '/teacher/me/schedule',
      query: {'date': date},
    );
    final list = CrmApiService.rows(body['data']);
    return list
        .whereType<Map<String, dynamic>>()
        .map((row) => CrmApiService.parse(() => CrmScheduleSlot.fromJson(row)))
        .toList();
  }

  /// `GET /api/teacher/me/schedule/semester?semester=`.
  static Future<List<CrmScheduleSlot>> scheduleForSemester(
    String semester,
  ) async {
    final body = await CrmApiService.sendMap(
      'GET',
      '/teacher/me/schedule/semester',
      query: {'semester': semester},
    );
    final list = CrmApiService.rows(body['data']);
    return list
        .whereType<Map<String, dynamic>>()
        .map((row) => CrmApiService.parse(() => CrmScheduleSlot.fromJson(row)))
        .toList();
  }

  /// `GET /api/teacher/me/classes?semester=`. `semester` bỏ trống dùng mặc
  /// định của server (học kỳ hiện tại); truyền `'all'` để lấy mọi học kỳ.
  static Future<List<CrmTeacherClass>> classes({String? semester}) async {
    final body = await CrmApiService.sendMap(
      'GET',
      '/teacher/me/classes',
      query: (semester == null || semester.isEmpty)
          ? null
          : {'semester': semester},
    );
    final list = CrmApiService.rows(body['classes']);
    return list
        .whereType<Map<String, dynamic>>()
        .map((row) => CrmApiService.parse(() => CrmTeacherClass.fromJson(row)))
        .toList();
  }

  static Future<({List<CrmTeacherClass> data, DateTime savedAt, bool fresh})>
  classesCached({
    String? semester,
    void Function(List<CrmTeacherClass> c, DateTime savedAt)? onStored,
  }) async {
    List<CrmTeacherClass> parse(dynamic body) {
      final list = body is Map ? body['classes'] : null;
      if (list is! List || list.any((row) => row is! Map<String, dynamic>)) {
        throw EmsException(
          'Máy chủ trả về danh sách lớp không đọc được. Vui lòng thử lại.',
        );
      }
      return list
          .whereType<Map<String, dynamic>>()
          .map(
            (row) => CrmApiService.parse(() => CrmTeacherClass.fromJson(row)),
          )
          .toList();
    }

    final r = await CrmApiService.sendCached(
      '/teacher/me/classes',
      validate: parse,
      query: (semester == null || semester.isEmpty)
          ? null
          : {'semester': semester},
      onStored: onStored == null ? null : (d, at) => onStored(parse(d), at),
    );
    return (data: parse(r.data), savedAt: r.savedAt, fresh: r.fresh);
  }

  /// `GET /api/teacher/me/classes/:sectionId/students`.
  static Future<List<CrmClassStudent>> classStudents(String sectionId) async {
    final body = await CrmApiService.sendMap(
      'GET',
      '/teacher/me/classes/$sectionId/students',
    );
    final list = CrmApiService.rows(body['students']);
    return list
        .whereType<Map<String, dynamic>>()
        .map((row) => CrmApiService.parse(() => CrmClassStudent.fromJson(row)))
        .toList();
  }

  /// `GET /api/teacher/me/classes/:sectionId/attendance`. Trả về PHẲNG (một
  /// dòng cho mỗi cặp buổi/học viên) — xem [CrmAttendanceRow] để biết vì sao
  /// đây chỉ là bản chụp CRM, không phải điểm danh EMS thật.
  static Future<List<CrmAttendanceRow>> classAttendance(
    String sectionId,
  ) async => (await classAttendanceResult(sectionId)).rows;

  /// Như [classAttendance] nhưng kèm `plan` (null nếu máy chủ cũ không gửi).
  static Future<CrmAttendanceResult> classAttendanceResult(
    String sectionId,
  ) async {
    final body = await CrmApiService.sendMap(
      'GET',
      '/teacher/me/classes/$sectionId/attendance',
    );
    final rows = CrmApiService.rows(body['attendance'])
        .map((row) => CrmApiService.parse(() => CrmAttendanceRow.fromJson(row)))
        .toList();
    return CrmAttendanceResult(
      rows: rows,
      plan: CrmClassPlan.tryParse(body['plan']),
    );
  }

  /// `GET /api/teacher/me/exams?semester=`. Thay IMS `giangvien/lichthi`.
  ///
  /// GHI CHÚ TRIỂN KHAI (2026-09-24): route này (`routes/portals/teacher-
  /// exams.js`, bot S3) mới chỉ có trên nhánh làm việc riêng của S3, CHƯA lên
  /// `main`/prod của crm-clean tại thời điểm viết file này. Gọi hàm này trước
  /// khi route đó được gộp sẽ trả 404 — màn hình xử lý như một lỗi mạng bình
  /// thường (hiện "Thử lại"), không có gì phải sửa ở phía app khi route lên
  /// prod. Xem `docs/ims_to_crm_teacher_map.md`.
  static Future<List<CrmTeacherExam>> exams({String? semester}) async {
    final body = await CrmApiService.sendMap(
      'GET',
      '/teacher/me/exams',
      query: (semester == null || semester.isEmpty)
          ? null
          : {'semester': semester},
    );
    final list = CrmApiService.rows(body['exams']);
    return list
        .whereType<Map<String, dynamic>>()
        .map((row) => CrmApiService.parse(() => CrmTeacherExam.fromJson(row)))
        .toList();
  }

  /// All student-care pages; a complete last-good copy when offline.
  static Future<({List<TeacherCareStudent> data, DateTime savedAt, bool fresh})>
  studentCare() => TeacherStudentsApi.students();

  static Future<TeacherCareStudent> studentCareOne(String mssv) =>
      TeacherStudentsApi.student(mssv);
}

/// `GET /api/teacher/me/overview` — toàn bộ payload.
class CrmTeacherOverview {
  final CrmTeacherProfile teacher;
  final List<CrmSemester> semesters;
  final String? currentSemester;
  final String? todayDate;
  final List<CrmScheduleSlot> todaySessions;
  final List<CrmScheduleSlot> semesterSlots;

  /// Every dated meeting of the semester, for the week dots. Null when the
  /// payload has no `semester_session_starts` (older server or stored copy);
  /// empty means the semester has no meetings.
  final List<({String ngay, String tgBatDau})>? semesterSessionStarts;
  final CrmTeacherSummary summary;

  const CrmTeacherOverview({
    required this.teacher,
    this.semesters = const [],
    this.currentSemester,
    this.todayDate,
    this.todaySessions = const [],
    this.semesterSlots = const [],
    this.semesterSessionStarts,
    this.summary = const CrmTeacherSummary(),
  });

  factory CrmTeacherOverview.fromJson(Map<String, dynamic> j) {
    final teacherJson =
        (j['teacher'] as Map?)?.cast<String, dynamic>() ?? const {};
    final semJson = (j['semesters'] as List?) ?? const [];
    final todayJson = (j['today_sessions'] as List?) ?? const [];
    final slotsJson = (j['semester_slots'] as List?) ?? const [];
    final startsJson = j['semester_session_starts'] as List?;
    final summaryJson =
        (j['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    return CrmTeacherOverview(
      teacher: CrmTeacherProfile.fromJson(teacherJson),
      semesters: semJson
          .whereType<Map<String, dynamic>>()
          .map(CrmSemester.fromJson)
          .toList(),
      currentSemester: j['current_semester']?.toString(),
      todayDate: j['today_date']?.toString(),
      todaySessions: todayJson
          .whereType<Map<String, dynamic>>()
          .map(CrmScheduleSlot.fromJson)
          .toList(),
      semesterSlots: slotsJson
          .whereType<Map<String, dynamic>>()
          .map(CrmScheduleSlot.fromJson)
          .toList(),
      semesterSessionStarts: startsJson
          ?.whereType<Map<String, dynamic>>()
          .map(
            (s) => (
              ngay: s['ngay']?.toString() ?? '',
              tgBatDau: s['tgbatdau']?.toString() ?? '',
            ),
          )
          .toList(),
      summary: CrmTeacherSummary.fromJson(summaryJson),
    );
  }
}
