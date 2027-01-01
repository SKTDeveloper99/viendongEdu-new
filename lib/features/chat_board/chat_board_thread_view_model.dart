import 'package:flutter/foundation.dart';

import '../../core/network/ems_exception.dart';
import '../../data/chat_board_repository.dart';
import '../../models/chat_board.dart';
import 'chat_board_errors.dart';

/// One conversation, read only; admins also change who may see it.
class ChatBoardThreadViewModel extends ChangeNotifier {
  final ChatBoardRepository _repo;
  final String conversationId;
  ChatBoardThreadViewModel(this._repo, this.conversationId);

  static const lostText = 'Bạn không còn quyền xem cuộc trao đổi này.';
  static const neverText =
      'Không mở được cuộc trao đổi này. Có thể bạn chưa được chia sẻ, '
      'hoặc máy chủ chưa có tính năng này.';

  ChatBoardDetail? detail;

  /// Set with [detail] null once the server refuses this conversation.
  String? gone;
  String? error;
  Object? authError;

  /// A share or unshare is on its way; a second one is not started.
  bool busy = false;
  bool _opened = false;
  bool _disposed = false;
  int _request = 0;
  int _applied = 0;

  /// Reads started before or during a write are stale.
  int _writes = 0;

  Future<void> load() async {
    final request = ++_request;
    final writes = _writes;
    bool stale() => _disposed || writes != _writes || request < _applied;
    try {
      final next = await _repo.detail(conversationId, poll: _opened);
      if (stale()) return;
      _applied = request;
      _apply(next);
    } catch (e) {
      if (stale()) return;
      _applied = request;
      if (e is EmsException && e.statusCode == 401) authError = e;
      if (chatBoardNoAccess(e)) {
        detail = null;
        error = null;
        gone = _opened ? lostText : neverText;
      } else {
        error = chatBoardErrorText(e);
      }
    }
    _notify();
  }

  Future<List<ChatBoardPerson>> people(String q) => _repo.people(q);

  /// Null when done, otherwise the text to show.
  Future<String?> share(String userId, String reason) =>
      _write(() => _repo.share(conversationId, userId, reason));

  Future<String?> unshare(String userId) =>
      _write(() => _repo.unshare(conversationId, userId));

  Future<String?> _write(Future<ChatBoardDetail> Function() call) async {
    if (busy) return 'Đang gửi, vui lòng chờ.';
    busy = true;
    _writes++;
    _notify();
    String? failed;
    var refused = false;
    try {
      final next = await call();
      _writes++;
      _apply(next);
    } catch (e) {
      _writes++;
      if (e is EmsException && e.statusCode == 401) authError = e;
      refused = chatBoardNoAccess(e);
      failed = chatBoardErrorText(e);
    }
    busy = false;
    _notify();
    // The refusal may be about this conversation itself: ask again.
    if (refused && !_disposed) await load();
    return failed;
  }

  void _apply(ChatBoardDetail next) {
    detail = next;
    gone = null;
    error = null;
    _opened = true;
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
