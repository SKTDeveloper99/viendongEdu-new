import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/network/ems_exception.dart';
import '../../data/chat_board_repository.dart';
import '../../models/chat_board.dart';
import 'chat_board_errors.dart';

/// One page of conversations for the current search and target.
class ChatBoardListViewModel extends ChangeNotifier {
  final ChatBoardRepository _repo;
  ChatBoardListViewModel(this._repo);

  static const debounce = Duration(milliseconds: 350);
  static const noAccessText =
      'Bạn không còn quyền xem mục này, hoặc máy chủ chưa có tính năng này.';

  String query = '';
  String target = '';
  int page = 1;

  /// Null until the first answer for the current search and target.
  ChatBoardPage? result;
  String? error;
  Object? authError;
  Timer? _timer;
  int _request = 0;
  bool _disposed = false;

  bool get hasNext => result != null && page * result!.pageSize < result!.total;

  void search(String text) {
    _timer?.cancel();
    _timer = Timer(debounce, () {
      if (text.trim() == query) return;
      query = text.trim();
      _restart();
    });
  }

  void setTarget(String value) {
    if (value == target) return;
    target = value;
    _restart();
  }

  void goTo(int next) {
    page = next;
    result = null;
    _notify();
    load();
  }

  void _restart() => goTo(1);

  /// Only the answer of the newest call is shown.
  Future<void> load() async {
    final request = ++_request;
    try {
      final next = await _repo.list(q: query, target: target, page: page);
      if (_disposed || request != _request) return;
      // The last row of a later page went away.
      if (next.conversations.isEmpty && page > 1) return goTo(1);
      result = next;
      error = null;
    } catch (e) {
      if (_disposed || request != _request) return;
      if (e is EmsException && e.statusCode == 401) authError = e;
      if (chatBoardNoAccess(e)) {
        result = null;
        error = noAccessText;
      } else {
        error = chatBoardErrorText(e);
      }
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
