/// Lỗi từ EMS. `code` là mã máy ổn định (ví dụ 'account_deactivated'),
/// `message` là câu tiếng Việt hiển thị cho người dùng.
class EmsException implements Exception {
  final String message;
  final String? code;
  final int? statusCode;

  /// Token used by the failed request, so a late 401 cannot end a new login.
  final String? requestToken;
  EmsException(this.message, {this.code, this.statusCode, this.requestToken});

  /// The token changed while a request ran (sign-out, a new login, a
  /// password change): the phone's own state, never a server refusal.
  EmsException.sessionChanged()
    : this(
        'Phiên đăng nhập đã thay đổi.',
        statusCode: 403,
        code: sessionChangedCode,
      );

  static const sessionChangedCode = 'session_changed';

  /// EMS đã trả lời rằng tài khoản không được phép dùng EMS.
  ///
  /// 401 thường chỉ có nghĩa là một token đã hết hạn. Giữ nó ở đường thử lại;
  /// nếu coi 401 là từ chối vĩnh viễn, một phiên cũ có thể khoá EMS cho tới khi
  /// tiến trình ứng dụng được khởi động lại.
  bool get isDeliberateDenial => statusCode == 403 || statusCode == 404;

  @override
  String toString() => message;
}

/// Học viên đã quẹt cổng nhưng đang bị ghi VẮNG mà chưa có lý do.
class EmsPunchedStudent {
  final String mssv;
  final DateTime? punchedAt;
  const EmsPunchedStudent({required this.mssv, this.punchedAt});
}

/// 422 có chủ đích từ EMS, không phải sự cố. Kế thừa [EmsException] để mọi
/// `catch (EmsException)` sẵn có vẫn bắt được, nhưng mang theo danh sách người.
class EmsPunchConflict extends EmsException {
  final List<EmsPunchedStudent> students;
  EmsPunchConflict(super.message, {required this.students, super.statusCode})
    : super(code: 'punch_conflict_needs_reason');

  /// Builds the conflict from the 422 JSON body (`students` list).
  factory EmsPunchConflict.fromBody(
    Map<String, dynamic> map,
    String message,
    int statusCode,
  ) {
    final raw = map['students'];
    return EmsPunchConflict(
      message,
      students: (raw is List)
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(
                  (e) => EmsPunchedStudent(
                    mssv: e['mssv']?.toString() ?? '',
                    punchedAt: DateTime.tryParse(
                      e['punched_at']?.toString() ?? '',
                    )?.toLocal(),
                  ),
                )
                .toList()
          : const [],
      statusCode: statusCode,
    );
  }
}

/// Keep parser/plugin exceptions out of product copy.
String crmErrorMessage(Object error) => error is EmsException
    ? error.message
    : 'Không đọc được dữ liệu. Vui lòng thử lại.';

/// Normalize typed JSON failures before they reach a screen or draft loader.
T parseCrmResponse<T>(T Function() decode) {
  try {
    return decode();
  } on EmsException {
    rethrow;
  } catch (_) {
    throw EmsException(
      'Máy chủ trả về dữ liệu không đọc được. Vui lòng thử lại.',
    );
  }
}
