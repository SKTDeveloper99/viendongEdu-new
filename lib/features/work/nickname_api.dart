import '../../services/crm_api_service.dart';

/// Biệt danh: the word I use for a colleague, kept on the server so the web
/// and the phone show the same ones (`/api/v1/nicknames`, private to me,
/// answers 404 while the server's switch is off).
abstract final class NicknameApi {
  /// `GET /v1/nicknames` → `[{person_user_id, nickname, full_name}]`.
  /// Empty when the server has the switch off or is older.
  static Future<List<Map<String, dynamic>>> list() async {
    try {
      final b = await CrmApiService.sendMap('GET', '/v1/nicknames');
      return CrmApiService.rows(b['nicknames'] ?? const []);
    } on EmsException catch (e) {
      if (e.statusCode == 404) return const [];
      rethrow;
    }
  }

  /// `PUT /v1/nicknames/:userId {nickname}`.
  static Future<void> set(String userId, String nickname) =>
      CrmApiService.sendMap(
        'PUT',
        '/v1/nicknames/$userId',
        body: {'nickname': nickname},
      );

  /// `DELETE /v1/nicknames/:userId`.
  static Future<void> clear(String userId) =>
      CrmApiService.sendMap('DELETE', '/v1/nicknames/$userId');
}
