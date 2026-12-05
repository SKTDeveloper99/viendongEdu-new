import '../../services/crm_api_service.dart';

/// Server call of the "Việc phải làm trước" gate.
class GateApi {
  const GateApi._();

  /// Tells the server this person confirmed gate [id]. Callers ignore a
  /// failure: the local key already holds the confirmation.
  static Future<void> ack(String id) async {
    await CrmApiService.sendMap('POST', '/app/gate-ack', body: {'id': id});
  }
}
