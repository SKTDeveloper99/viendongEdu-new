import '../../services/crm_api_service.dart';

abstract final class StudentCasesApi {
  /// Cases assigned to the signed-in teacher. EMS decides visibility and
  /// whether a submitted answer needs approval.
  static Future<List<TeacherStudentCase>> myOpenStudentCases() async {
    final body = await CrmApiService.sendMap('GET', '/student-cases/my-open');
    final rows = CrmApiService.rows(body['cases']);
    return rows
        .whereType<Map<String, dynamic>>()
        .map(
          (row) => CrmApiService.parse(() => TeacherStudentCase.fromJson(row)),
        )
        .where((item) => item.id.isNotEmpty)
        .toList();
  }

  static Future<TeacherCaseAnswer> answerStudentCase(
    String caseId,
    String answer,
  ) async {
    final body = await CrmApiService.sendMap(
      'POST',
      '/student-cases/my-open/${Uri.encodeComponent(caseId)}/answer',
      body: {'answer': answer.trim()},
    );
    return CrmApiService.parse(() => TeacherCaseAnswer.fromJson(body));
  }
}
