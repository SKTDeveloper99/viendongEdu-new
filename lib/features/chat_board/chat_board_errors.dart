import '../../core/network/ems_exception.dart';

String chatBoardErrorText(Object e) =>
    e is EmsException ? e.message : 'Đã xảy ra lỗi. Vui lòng thử lại.';

/// Not shared with this person (any more), or an older server.
bool chatBoardNoAccess(Object e) =>
    e is EmsException && (e.statusCode == 404 || e.statusCode == 403);
