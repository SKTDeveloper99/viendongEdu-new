import '../../features/tiep_nhan/tiep_nhan_models.dart';
import '../../features/tiep_nhan_chat/chat_models.dart';
import '../../services/crm_api_service.dart';

/// Student side of "Tiếp nhận": `/api/v1/student/tiep-nhan`. The MSSV comes
/// from the token, never from the body.
abstract final class TiepNhanApi {
  static const _base = '/v1/student/tiep-nhan';

  static Future<TiepNhanTicket> claim(String code) async {
    final body = await CrmApiService.sendMap(
      'POST',
      '$_base/claim',
      body: {'code': code},
    );
    return CrmApiService.parse(
      () => TiepNhanTicket.fromJson(body['ticket'] as Map<String, dynamic>),
    );
  }

  static Future<TiepNhanMyCode> myCode() async {
    final body = await CrmApiService.sendMap('POST', '$_base/my-code');
    return CrmApiService.parse(() => TiepNhanMyCode.fromJson(body));
  }

  static Future<List<TiepNhanTicket>> list() async {
    final body = await CrmApiService.sendMap('GET', '$_base/');
    return CrmApiService.parse(() => TiepNhanTicket.listFrom(body['tickets']));
  }

  static Future<void> confirm(String id, {required bool yes}) async {
    await CrmApiService.sendMap(
      'POST',
      '$_base/$id/confirm',
      body: {'answer': yes ? 'yes' : 'no'},
    );
  }

  static Future<void> verdict(
    String id, {
    required bool done,
    required int rating,
    required List<String> tags,
    String? comment,
  }) async {
    await CrmApiService.sendMap(
      'POST',
      '$_base/$id/verdict',
      body: {
        'verdict': done ? 'done' : 'not_done',
        'rating': rating,
        if (tags.isNotEmpty) 'tags': tags,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      },
    );
  }

  // ── chat v2 ──

  static TiepNhanTicket _ticket(Map<String, dynamic> body) =>
      TiepNhanTicket.fromJson(body['ticket'] as Map<String, dynamic>);

  static Future<(TiepNhanTicket, List<ChatMessage>)> detail(String id) async {
    final body = await CrmApiService.sendMap('GET', '$_base/$id');
    return CrmApiService.parse(
      () => (_ticket(body), ChatMessage.listFrom(body['messages'])),
    );
  }

  static Future<(TiepNhanTicket, ChatMessage)> send(
    String id,
    String text,
    String clientId,
  ) async {
    final body = await CrmApiService.sendMap(
      'POST',
      '$_base/$id/messages',
      body: {'body': text, 'client_id': clientId},
    );
    return CrmApiService.parse(
      () => (
        _ticket(body),
        ChatMessage.fromJson(body['message'] as Map<String, dynamic>),
      ),
    );
  }

  static Future<void> topic(String id, String category) => CrmApiService.sendMap(
    'POST',
    '$_base/$id/topic',
    body: {'category': category},
  );

  /// Returns the id of the new Hỏi nhà trường conversation.
  static Future<String> move(String id, String text) async {
    final body = await CrmApiService.sendMap(
      'POST',
      '$_base/$id/move',
      body: {'body': text},
    );
    return CrmApiService.parse(() => body['conversation_id'].toString());
  }

  /// "Chưa xong" and "Mở lại phiếu": a reason the staff reads, no stars.
  static Future<void> notDone(String id, String reason) =>
      CrmApiService.sendMap(
        'POST',
        '$_base/$id/verdict',
        body: {'verdict': 'not_done', 'reason': reason},
      );
}
