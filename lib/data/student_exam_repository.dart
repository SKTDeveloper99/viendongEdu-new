import '../models/crm_student_exams.dart';
import '../services/crm_student_api.dart';

typedef CachedExams = ({
  CrmStudentExamsView data,
  DateTime savedAt,
  bool fresh,
});

/// Wraps `GET /api/student/me/exams`: all semesters, or one when [semester]
/// is given. Offline it answers with the last good copy (`fresh: false`).
/// Any other failure surfaces as the original exception.
class StudentExamRepository {
  const StudentExamRepository();

  Future<CachedExams> exams({String? semester}) =>
      CrmStudentApi.examsCached(semester: semester);
}
