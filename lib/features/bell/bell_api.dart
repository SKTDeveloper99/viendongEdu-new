import '../../services/crm_api_service.dart';

/// The bell's work rows (`/v1/notifications?work=1`) and marking one read.
abstract final class BellApi {
  static Future<List<Map<String, dynamic>>> workRows() async {
    final b = await CrmApiService.sendMap(
      'GET',
      '/v1/notifications',
      query: const {'limit': '50', 'work': '1'},
    );
    return CrmApiService.rows(b['notifications'] ?? const []);
  }

  static Future<void> markRead(String kind, String id) => CrmApiService.sendMap(
    'PATCH',
    '/v1/notifications/$kind/$id/read',
  ).then((_) {}, onError: (_) {});

  /// Đọc hết: `POST /v1/notifications/mark-all-read` → `{ok, updated}`.
  /// Errors reach the caller (no silent loop, no fake success).
  static Future<void> markAllRead() =>
      CrmApiService.sendMap('POST', '/v1/notifications/mark-all-read');
}
