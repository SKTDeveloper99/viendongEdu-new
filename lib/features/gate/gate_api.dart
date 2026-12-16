import '../../services/crm_api_service.dart';
import '../../services/ems_upload.dart';

/// Server calls of the "Việc phải làm trước" gate.
class GateApi {
  const GateApi._();

  /// Tells the server this person confirmed gate [id]. Callers ignore a
  /// failure: the local key already holds the confirmation.
  static Future<void> ack(String id) async {
    await CrmApiService.sendMap('POST', '/app/gate-ack', body: {'id': id});
  }

  /// Sends the answers of a form gate. Throws [EmsException] when the server
  /// refuses (its message is shown) or the network fails.
  static Future<void> answer(String id, Map<String, Object?> answers) async {
    await CrmApiService.sendMap(
      'POST',
      '/app/gate-answer',
      body: {'id': id, 'answers': answers},
    );
  }

  /// "Để sau": the server holds the gate back for a while. Best effort.
  static Future<void> later(String id) async {
    await CrmApiService.sendMap(
      'POST',
      '/app/gate-answer',
      body: {'id': id, 'later': true},
    );
  }

  /// Sends one photo or file for a field; returns the file id to answer with.
  /// A photo is shrunk first ([EmsUpload.files] does it).
  static Future<String> upload({
    required String gateId,
    required String fieldId,
    required List<int> bytes,
    required String filename,
  }) async {
    final r = await EmsUpload.file(
      '/app/gate-upload',
      bytes: bytes,
      filename: filename,
      fields: {'id': gateId, 'field': fieldId},
    );
    final id = '${r['file_id'] ?? ''}';
    if (id.isEmpty) throw EmsException('Không gửi được tệp. Thử lại.');
    return id;
  }
}
