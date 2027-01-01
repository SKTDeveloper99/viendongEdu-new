import 'package:flutter/foundation.dart';

import '../../core/network/ems_exception.dart';
import '../../data/student_support_repository.dart';
import '../../models/support_request.dart';

/// One request: its conversation and the owner's reply.
class SupportRequestViewModel extends ChangeNotifier {
  final StudentSupportRepository _repo;
  final String requestId;
  SupportRequestViewModel(this._repo, this.requestId);

  static const changedText =
      'Yêu cầu vừa có thay đổi. Xem tin mới rồi bấm gửi lại.';

  SupportDetail? detail;
  String? error;
  Object? authError;
  bool _sending = false;
  bool _disposed = false;

  /// A reply whose answer never arrived, and the messages seen before it was
  /// first sent. The server has no send id, so a retry looks before posting.
  String? _unconfirmed;
  Set<String> _before = const {};

  Future<void> load() async {
    try {
      _apply(await _repo.detail(requestId));
    } catch (e) {
      if (e is EmsException && e.statusCode == 401) authError = e;
      error = e is EmsException
          ? e.message
          : 'Đã xảy ra lỗi. Vui lòng thử lại.';
    }
    _notify();
  }

  /// Returns when the reply is on the server; throws otherwise, and the
  /// composer keeps the text.
  Future<void> send(String body) async {
    final shown = detail;
    if (shown == null || _sending) {
      throw EmsException('Chưa gửi được. Vui lòng thử lại.');
    }
    _sending = true;
    final retry = _unconfirmed == body;
    if (!retry) {
      _unconfirmed = null;
      _before = {for (final m in shown.messages) m.id};
    }
    try {
      if (retry) {
        _apply(await _repo.detail(requestId));
        if (_delivered(body)) return;
      }
      _apply(await _repo.reply(requestId, body, detail!.request.version));
      _unconfirmed = null;
    } on EmsException catch (e) {
      if (e.statusCode == 401) {
        authError = e;
      } else if (e.statusCode == 409) {
        await load();
        if (retry && _delivered(body)) return;
        throw EmsException(changedText, statusCode: 409);
      } else if (e.statusCode == null || e.statusCode! >= 500) {
        _unconfirmed = body;
      }
      rethrow;
    } finally {
      _sending = false;
      _notify();
    }
  }

  bool _delivered(String body) {
    final found = detail!.messages.any(
      (m) => !m.fromStudent && m.body == body && !_before.contains(m.id),
    );
    if (found) _unconfirmed = null;
    return found;
  }

  /// A slow older read must not undo a newer one.
  void _apply(SupportDetail next) {
    error = null;
    if (next.request.version >= (detail?.request.version ?? 0)) detail = next;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
