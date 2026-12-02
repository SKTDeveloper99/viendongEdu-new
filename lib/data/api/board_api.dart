import '../../services/crm_api_service.dart';

abstract final class BoardApi {
  // ── Bảng tin ───────────────────────────────────────────────────────────────
  //
  // 401 ở bất kỳ lời gọi nào dưới đây nghĩa là phiên EMS đã hết hạn — không
  // còn token IMS để đối chiếu lại nữa. Nơi gọi bắt EmsException(statusCode:
  // 401), gọi AppSession.clear() rồi điều hướng về '/login'.

  static Future<List<AnnouncementItem>> board({int limit = 50}) async {
    final body = await CrmApiService.sendMap(
      'GET',
      '/v1/student/board?limit=$limit',
    );
    final items = CrmApiService.rows(body['items']);
    return items
        .whereType<Map<String, dynamic>>()
        .map((row) => CrmApiService.parse(() => AnnouncementItem.fromJson(row)))
        .toList();
  }

  /// [board] through the disk cache; [onStored] paints the stored copy first.
  static Future<({List<AnnouncementItem> data, DateTime savedAt, bool fresh})>
  boardCached({
    int limit = 50,
    void Function(List<AnnouncementItem> items, DateTime savedAt)? onStored,
  }) async {
    List<AnnouncementItem> parse(dynamic body) {
      final items = body is Map ? body['items'] : null;
      if (items is! List || items.any((row) => row is! Map<String, dynamic>)) {
        throw EmsException(
          'Máy chủ trả về bảng tin không đọc được. Vui lòng thử lại.',
        );
      }
      return items
          .whereType<Map<String, dynamic>>()
          .map(
            (row) => CrmApiService.parse(() => AnnouncementItem.fromJson(row)),
          )
          .toList();
    }

    final r = await CrmApiService.sendCached(
      '/v1/student/board',
      validate: parse,
      query: {'limit': '$limit'},
      onStored: onStored == null ? null : (d, at) => onStored(parse(d), at),
    );
    return (data: parse(r.data), savedAt: r.savedAt, fresh: r.fresh);
  }

  static Future<BoardUnread> unreadCount() async {
    final body = await CrmApiService.sendMap(
      'GET',
      '/v1/student/board/unread-count',
    );
    return CrmApiService.parse(() => BoardUnread(
      unread: (body['unread'] as num?)?.toInt() ?? 0,
      mustReadPending: (body['must_read_pending'] as num?)?.toInt() ?? 0,
    ));
  }

  /// Gắn installation Firebase hiện tại với chính học viên đã đăng nhập EMS.
  /// MSSV không nằm trong body: server lấy nó từ token EMS đã ký.
  static Future<void> registerStudentDevice(
    String fcmToken, {
    String? platform,
    String? appVersion,
  }) async {
    await CrmApiService.sendMap(
      'POST',
      '/v1/student/board/devices',
      body: {
        'fcm_token': fcmToken,
        'platform': ?platform,
        'app_version': ?appVersion,
      },
    );
  }

  static Future<void> revokeStudentDevice(String fcmToken) async {
    await CrmApiService.sendMap(
      'DELETE',
      '/v1/student/board/devices',
      body: {'fcm_token': fcmToken},
    );
  }

  /// Đóng dấu đã đọc. Idempotent ở phía server: gọi lại không đổi mốc thời gian.
  static Future<void> markRead(String id) {
    return CrmApiService.sendMap('POST', '/v1/student/board/$id/read');
  }

  /// Xác nhận đã đọc và hiểu. Server đóng cả hai mốc trong một câu lệnh.
  static Future<void> acknowledge(String id) {
    return CrmApiService.sendMap('POST', '/v1/student/board/$id/acknowledge');
  }
}
