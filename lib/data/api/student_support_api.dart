import '../../models/support_request.dart';
import '../../services/crm_api_service.dart';

/// `/api/student-support` for the staff member who owns a request. The server
/// decides who may read and who may answer.
abstract final class StudentSupportApi {
  static const _base = '/student-support';

  /// Assigned and not yet confirmed by the student.
  static Future<List<SupportRequest>> ongoing() async {
    final b = await CrmApiService.sendMap(
      'GET',
      _base,
      query: const {'bucket': 'ongoing'},
    );
    return CrmApiService.rows(
      b['requests'],
    ).map(SupportRequest.fromJson).toList();
  }

  static Future<SupportDetail> detail(String id) async =>
      _parse(await CrmApiService.sendMap('GET', _path(id)));

  /// A reply the student reads in Hỏi nhà trường.
  static Future<SupportDetail> reply(
    String id,
    String text,
    int version,
  ) async => _parse(
    await CrmApiService.sendMap(
      'POST',
      '${_path(id)}/note',
      body: {'note': text, 'visibility': 'student', 'version': version},
    ),
  );

  static String _path(String id) => '$_base/${Uri.encodeComponent(id)}';

  static SupportDetail _parse(Map<String, dynamic> b) =>
      CrmApiService.parse(() => SupportDetail.fromJson(b));
}
