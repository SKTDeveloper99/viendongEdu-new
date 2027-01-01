import '../../services/crm_api_service.dart';

/// Only the isolated TEST routes. No student or CloudGO write endpoints.
abstract final class AdmissionsTestApi {
  static const _base = '/v1/tuyensinh-test';

  static Future<Map<String, dynamic>> read(String resource) =>
      CrmApiService.sendMap('GET', '$_base/$resource');

  static Future<void> claim(String id) => CrmApiService.sendMap(
    'POST',
    '$_base/journeys',
    body: {'cloudgo_lead_id': id, 'manual': false},
  );

  static Future<void> admit(String id, String system) => CrmApiService.sendMap(
    'POST',
    '$_base/journeys/$id/admit',
    body: {'he': system, 'class_code': 'TEST_TS27_$system'},
  );

  static Future<void> credit(String id, String adviser) =>
      CrmApiService.sendMap(
        'POST',
        '$_base/journeys/$id/credit',
        body: {'counsellor_id': adviser},
      );
}
