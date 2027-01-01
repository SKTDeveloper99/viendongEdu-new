import 'package:flutter/foundation.dart';

import '../../core/network/ems_exception.dart';
import '../../data/tiep_nhan_staff_repository.dart';
import '../tiep_nhan_chat/chat_models.dart';
import 'tiep_nhan_staff_errors.dart';
import 'tiep_nhan_staff_models.dart';

const ticketGivenAwayText = 'Phiếu này đã được giao cho người khác.';

/// One ticket: load, save content, close, accept or return a transfer.
class TiepNhanDetailViewModel extends ChangeNotifier {
  final TiepNhanStaffRepository _repo;
  final String id;
  TiepNhanDetailViewModel(this._repo, this.id);

  StaffTicketDetail? detail;
  String? error;
  bool busy = false;

  /// True once something changed, so the list behind refreshes.
  bool changed = false;
  bool _disposed = false;

  int _request = 0;

  /// A v2 ticket that was readable now answers 404: it belongs to someone
  /// else. Nothing more is read; the typed text stays on disk.
  bool gone = false;

  Future<void> load() async {
    if (gone) return;
    final request = ++_request;
    try {
      final d = await _repo.detail(id);
      // An older answer must not undo a newer one (10 s refresh, send).
      if (request != _request) return;
      detail = d;
      error = null;
    } catch (e) {
      if (request != _request) return;
      if (detail?.ticket.v2 != null &&
          e is EmsException &&
          e.statusCode == 404) {
        gone = true;
        changed = true;
      }
      error = staffErrorText(e);
    }
    if (!_disposed) notifyListeners();
  }

  /// Runs [call], reloads, and returns an error text or null.
  Future<String?> _act(Future<void> Function() call) async {
    busy = true;
    // "Báo đã xong" runs two calls; the screen may be left between them.
    if (!_disposed) notifyListeners();
    try {
      await call();
      changed = true;
      await load();
      return null;
    } catch (e) {
      if (e is EmsException && e.statusCode == 404) await load();
      return gone ? ticketGivenAwayText : staffErrorText(e);
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<String?> save({String? category, required String content}) =>
      _act(() => _repo.update(id, category: category, content: content));

  Future<String?> close(String result, String note) =>
      _act(() => _repo.close(id, result, note.trim()));

  /// Sends a chat message; throws so that the composer keeps the text.
  Future<void> send(String text, String clientId) async {
    final (ticket, message) = await _repo.send(id, text, clientId);
    changed = true;
    final d = detail;
    if (d == null || _disposed) return;
    _request++;
    detail = StaffTicketDetail(
      ticket,
      d.events,
      ChatMessage.appended(d.messages, message),
    );
    notifyListeners();
  }

  /// Returns an error text or null.
  Future<String?> move(String text) => _act(() => _repo.move(id, text));

  Future<List<StaffPerson>> people(String q) => _repo.people(q);

  Future<String?> reassign(String toUserId, String reason) =>
      _act(() => _repo.adminReassign(id, toUserId, reason));

  Future<String?> adminClose(String reason) =>
      _act(() => _repo.adminClose(id, reason));

  Future<String?> adminReopen(String reason) =>
      _act(() => _repo.adminReopen(id, reason));

  Future<String?> accept() => _act(() => _repo.acceptTransfer(id));

  Future<String?> giveBack(String reason) =>
      _act(() => _repo.returnTransfer(id, reason.trim()));

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
