import '../../services/crm_api_service.dart';

/// Duyệt nhiều (the web's Duyệt page): `GET /v1/tasks/review-queue` and
/// `POST /v1/tasks/review-queue/bulk`.
abstract final class BulkReviewApi {
  /// `{max_batch, groups:[{task_id, title, items:[{assignment_id,
  /// person_name, submitted_at, bulk_ok}]}]}`.
  static Future<Map<String, dynamic>> queue() =>
      CrmApiService.sendMap('GET', '/v1/tasks/review-queue');

  /// Duyệt the ticked hand-ins; the server checks each one for me.
  /// `{done_count, done, failed:[{assignment_id, error}]}`.
  static Future<Map<String, dynamic>> approve(
    List<({String taskId, String assignmentId})> items,
  ) => CrmApiService.sendMap(
    'POST',
    '/v1/tasks/review-queue/bulk',
    body: {
      'action': 'accept',
      'items': [
        for (final i in items)
          {'task_id': i.taskId, 'assignment_id': i.assignmentId},
      ],
    },
  );

  static List<Map<String, dynamic>> rows(Object? v) =>
      CrmApiService.rows(v ?? const []);
}
