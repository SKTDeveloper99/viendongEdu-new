import '../../models/chat_board.dart';
import '../../services/crm_api_service.dart';

/// `/api/chat-board`. Never cached on the phone.
abstract final class ChatBoardApi {
  static const _base = '/chat-board';

  static Future<ChatBoardPage> list({
    String q = '',
    String target = '',
    int page = 1,
  }) async {
    final b = await CrmApiService.sendMap(
      'GET',
      _base,
      query: {
        if (q.isNotEmpty) 'q': q,
        if (target.isNotEmpty) 'target': target,
        'page': '$page',
      },
    );
    return CrmApiService.parse(() => ChatBoardPage.fromJson(b));
  }

  static Future<ChatBoardDetail> detail(String id, {bool poll = false}) async =>
      _parse(
        await CrmApiService.sendMap(
          'GET',
          _path(id),
          query: poll ? const {'poll': '1'} : null,
        ),
      );

  static Future<List<ChatBoardPerson>> people(String q) async {
    final b = await CrmApiService.sendMap(
      'GET',
      '$_base/people',
      query: {'q': q},
    );
    return CrmApiService.rows(
      b['people'],
    ).map(ChatBoardPerson.fromJson).toList();
  }

  static Future<ChatBoardDetail> share(
    String id,
    String userId,
    String reason,
  ) async => _parse(
    await CrmApiService.sendMap(
      'POST',
      '${_path(id)}/viewers',
      body: {'user_id': userId, 'reason': reason},
    ),
  );

  static Future<ChatBoardDetail> unshare(String id, String userId) async =>
      _parse(
        await CrmApiService.sendMap(
          'DELETE',
          '${_path(id)}/viewers/${Uri.encodeComponent(userId)}',
        ),
      );

  static String _path(String id) => '$_base/${Uri.encodeComponent(id)}';

  static ChatBoardDetail _parse(Map<String, dynamic> b) =>
      CrmApiService.parse(() => ChatBoardDetail.fromJson(b));
}
