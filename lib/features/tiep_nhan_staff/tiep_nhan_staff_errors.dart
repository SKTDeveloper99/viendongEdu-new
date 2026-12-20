import '../../core/network/ems_exception.dart';

const staffNoRight = 'Bạn chưa được cấp quyền Tiếp nhận.';

/// True when the server refused because this person has no Tiếp nhận right.
bool staffIsNoRight(Object e) =>
    e is EmsException &&
    e.statusCode == 403 &&
    e.message.contains('chưa được cấp quyền');

/// Vietnamese text for any failure.
String staffErrorText(Object e) {
  if (e is EmsException) {
    if (e.statusCode == 404 || e.statusCode == 405) {
      return 'Tính năng đang được cập nhật, vui lòng thử lại sau.';
    }
    return e.message;
  }
  return 'Không kết nối được máy chủ. Vui lòng thử lại.';
}
