import '../../services/crm_api_service.dart';
import '../../services/ems_upload.dart';
import '../work/due_time.dart' show vnDueIso;

/// Native Nhóm (Overlord slice) on `routes/spaces/spaces.js` (`/api/spaces`).
abstract final class NhomApi {
  /// `GET /spaces` → `{spaces:[…], can_create}`.
  static Future<Map<String, dynamic>> list() =>
      CrmApiService.sendMap('GET', '/spaces');

  /// `GET /spaces/:id` → `{space, members, counts, can_manage,
  /// can_manage_members, me}`. `can_manage_members` (LAW P-32): admins, and
  /// the group's own active head.
  static Future<Map<String, dynamic>> one(String id) =>
      CrmApiService.sendMap('GET', '/spaces/$id');

  /// `POST /spaces/:id/members {user_id}` — LAW P-32: the group's head adds
  /// ordinary members (any active staff account); the server keeps the ring
  /// limits and answers a refusal in Vietnamese.
  static Future<Map<String, dynamic>> addMember(String id, String userId) =>
      CrmApiService.sendMap(
        'POST',
        '/spaces/$id/members',
        body: {'user_id': userId},
      );

  /// `DELETE /spaces/:id/members/:userId` — LAW P-32: the head removes
  /// ordinary members, never a head. Work already given is not deleted.
  static Future<Map<String, dynamic>> removeMember(String id, String userId) =>
      CrmApiService.sendMap('DELETE', '/spaces/$id/members/$userId');

  static Future<List<Map<String, dynamic>>> feed(String id) async {
    final b = await CrmApiService.sendMap('GET', '/spaces/$id/feed');
    return CrmApiService.rows(b['feed'] ?? const []);
  }

  /// The group's Tệp shelf (`GET /spaces/:id/files`): the newest version of
  /// each name, `{id, filename, mime_type, …}`.
  static Future<List<Map<String, dynamic>>> files(String id) async {
    final b = await CrmApiService.sendMap('GET', '/spaces/$id/files?limit=200');
    return CrmApiService.rows(b['files'] ?? const []);
  }

  /// One file onto the shelf (`POST /spaces/:id/files`, multipart `file`) →
  /// `{ok, file:{id, filename, …}, replaced}`. Bytes the group already holds
  /// are refused with 409 and a sentence naming the file.
  static Future<Map<String, dynamic>> addFile(
    String id,
    List<int> bytes, {
    required String filename,
    void Function(int sent, int total)? onProgress,
  }) => EmsUpload.files(
    '/spaces/$id/files',
    files: [(bytes: bytes, filename: filename)],
    onProgress: onProgress,
  );

  /// `GET /spaces/:id/tasks` → one row per person per piece.
  static Future<List<Map<String, dynamic>>> work(String id) async {
    final b = await CrmApiService.sendMap('GET', '/spaces/$id/tasks');
    return CrmApiService.rows(b['assignments'] ?? const []);
  }

  /// urgent: "Cần xem ngay" (a banner to the group, the sender's daily cap).
  static Future<Map<String, dynamic>> post(
    String id,
    String body, {
    bool urgent = false,
    String? requestId,
  }) => CrmApiService.sendMap(
    'POST',
    '/spaces/$id/posts',
    body: {
      'kind': 'discussion',
      'body': body,
      if (urgent) 'urgent': true,
      'client_request_id': ?requestId,
    },
  );

  /// `POST /spaces/:id/tasks {title, description?, due_at?, assignee_user_ids?, list_id?}`
  /// — without assignees, everyone else in the group receives it.
  static Future<Map<String, dynamic>> giveWork(
    String id, {
    required String title,
    String? description,
    DateTime? dueAt,
    List<String>? assigneeIds,
    String? listId,
  }) => CrmApiService.sendMap(
    'POST',
    '/spaces/$id/tasks',
    body: {
      'title': title,
      if (description != null && description.isNotEmpty)
        'description': description,
      if (dueAt != null) 'due_at': vnDueIso(dueAt),
      if (assigneeIds != null && assigneeIds.isNotEmpty)
        'assignee_user_ids': assigneeIds,
      'requires_review': true,
      // The table each receiver fills before "Nộp" (LAW T-49/T-58).
      'list_id': ?listId,
    },
  );
}

extension NhomApiFileShelf on NhomApi {
  /// `DELETE /spaces/:id/files/:fileId`: takes one name off the shelf.
  static Future<Map<String, dynamic>> removeFile(String id, String fileId) =>
      CrmApiService.sendMap('DELETE', '/spaces/$id/files/$fileId');
}
