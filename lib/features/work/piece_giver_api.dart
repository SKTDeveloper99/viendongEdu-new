import '../../services/crm_api_service.dart';
import 'work_api.dart';

/// The giver's side of a piece (`routes/tasks/tasks.js`): Lời khen, Sửa, and
/// Nhắc for the whole piece. The server decides who may; its sentence rides
/// the thrown [EmsException].
abstract final class PieceGiverApi {
  /// Lời khen: `POST /v1/tasks/:id/praise {body, assignment_id?}`. The id is
  /// sent only for a one-person praise, as the web does.
  static Future<void> praise(String id, String body, {String? assignmentId}) =>
      CrmApiService.sendMap(
        'POST',
        '/v1/tasks/$id/praise',
        body: {'body': body, 'assignment_id': ?assignmentId},
      );

  /// Sửa: `PATCH /v1/tasks/:id` with only the fields that changed (`title`,
  /// `description`, `due_at` as `YYYY-MM-DDTHH:mm:00+07:00` or null).
  static Future<void> edit(String id, Map<String, dynamic> fields) =>
      CrmApiService.sendMap('PATCH', '/v1/tasks/$id', body: fields);

  /// Nhắc for the whole piece: `POST /v1/tasks/:id/remind {}` → `{ok,
  /// reminded, as}`. Returns how many people were reminded.
  static Future<int> remindAll(String id) async {
    final b = await CrmApiService.sendMap(
      'POST',
      '/v1/tasks/$id/remind',
      body: const {},
    );
    return asInt(b['reminded']);
  }

  /// Huỷ việc for everyone: `POST /v1/tasks/:id/cancel {note}` → `{ok,
  /// cancelled}`. Creator only; refused (409) once anyone has handed in.
  static Future<void> cancel(String id, String note) => CrmApiService.sendMap(
    'POST',
    '/v1/tasks/$id/cancel',
    body: {'note': note},
  );

  /// Thêm người: `POST /v1/tasks/:id/assignees {user_ids}`.
  static Future<void> addPeople(String id, List<String> userIds) =>
      CrmApiService.sendMap(
        'POST',
        '/v1/tasks/$id/assignees',
        body: {'user_ids': userIds},
      );

  /// Bỏ khỏi việc: `DELETE /v1/tasks/:id/assignees/:userOrTeacherId`.
  static Future<void> removePerson(String id, String personId) =>
      CrmApiService.sendMap('DELETE', '/v1/tasks/$id/assignees/$personId');
}
