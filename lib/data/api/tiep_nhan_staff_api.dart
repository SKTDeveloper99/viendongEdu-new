import '../../features/tiep_nhan_staff/tiep_nhan_staff_models.dart';
import '../../services/crm_api_service.dart';

/// Staff / teacher side of "Tiếp nhận": `/api/tiep-nhan` (staff tokens).
abstract final class TiepNhanStaffApi {
  static const _base = '/tiep-nhan';

  static StaffTicket _ticket(Map<String, dynamic> body) => CrmApiService.parse(
    () => StaffTicket.fromJson(body['ticket'] as Map<String, dynamic>),
  );

  static Future<StaffCode> newCode() async {
    final body = await CrmApiService.sendMap('POST', '$_base/code', body: {});
    return CrmApiService.parse(() => StaffCode.fromJson(body));
  }

  static Future<StaffCodeStatus> codeStatus(String code) async {
    final body = await CrmApiService.sendMap('GET', '$_base/code/$code/status');
    return CrmApiService.parse(() => StaffCodeStatus.fromJson(body));
  }

  static Future<StaffTicket> studentCode(String code) async => _ticket(
    await CrmApiService.sendMap(
      'POST',
      '$_base/student-code',
      body: {'code': code},
    ),
  );

  /// [status]: open | closed | all | incoming.
  static Future<List<StaffTicket>> mine(String status) async {
    final body = await CrmApiService.sendMap(
      'GET',
      '$_base/mine',
      query: {'status': status},
    );
    return CrmApiService.parse(() => StaffTicket.listFrom(body['tickets']));
  }

  static Future<StaffTicketDetail> detail(String id) async {
    final body = await CrmApiService.sendMap('GET', '$_base/$id');
    return CrmApiService.parse(
      () => StaffTicketDetail(
        StaffTicket.fromJson(body['ticket'] as Map<String, dynamic>),
        StaffTicketEvent.listFrom(body['events']),
      ),
    );
  }

  static Future<void> update(String id, {String? category, String? content}) =>
      CrmApiService.sendMap(
        'POST',
        '$_base/$id/update',
        body: {
          'category': ?category,
          'content': ?content,
        },
      );

  static Future<void> close(String id, String result, String note) =>
      CrmApiService.sendMap(
        'POST',
        '$_base/$id/close',
        body: {'result': result, 'note': note},
      );

  static Future<void> notThisStudent(String id) =>
      CrmApiService.sendMap('POST', '$_base/$id/not-this-student', body: {});

  static Future<void> acceptTransfer(String id) =>
      CrmApiService.sendMap('POST', '$_base/$id/transfer/accept', body: {});

  static Future<void> returnTransfer(String id, String reason) =>
      CrmApiService.sendMap(
        'POST',
        '$_base/$id/transfer/return',
        body: {'reason': reason},
      );
}
