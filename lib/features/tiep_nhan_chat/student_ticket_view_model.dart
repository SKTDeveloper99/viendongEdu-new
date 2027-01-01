import 'package:flutter/foundation.dart';

import '../../data/tiep_nhan_repository.dart';
import '../tiep_nhan/tiep_nhan_models.dart';
import 'chat_models.dart';

/// One v2 ticket as its student sees it.
class StudentTicketViewModel extends ChangeNotifier {
  final TiepNhanRepository _repo;
  TiepNhanTicket ticket;
  StudentTicketViewModel(this._repo, this.ticket);

  List<ChatMessage> messages = const [];
  bool loaded = false;
  Object? error;
  int _request = 0;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Keeps what is on screen when the read fails.
  Future<void> refresh() async {
    final request = ++_request;
    try {
      final (t, m) = await _repo.detail(ticket.id);
      // An older answer must not undo a newer one.
      if (request != _request) return;
      ticket = t;
      messages = m;
      loaded = true;
      error = null;
    } catch (e) {
      if (request != _request) return;
      error = e;
    }
    _notify();
  }

  /// Throws so that the composer keeps the text.
  Future<void> send(String body, String clientId) async {
    try {
      final (t, m) = await _repo.send(ticket.id, body, clientId);
      _request++;
      ticket = t;
      messages = ChatMessage.appended(messages, m);
      error = null;
      _notify();
    } catch (_) {
      refresh(); // a refusal usually means the state changed
      rethrow;
    }
  }

  Future<void> topic(String category) async {
    await _repo.topic(ticket.id, category);
    await refresh();
  }

  Future<void> notDone(String reason) async {
    await _repo.notDone(ticket.id, reason);
    await refresh();
  }

  /// Returns the id of the new conversation.
  Future<String> move(String text) => _repo.move(ticket.id, text);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
