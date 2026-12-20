import 'package:flutter/foundation.dart';

import '../../data/tiep_nhan_staff_repository.dart';
import 'tiep_nhan_staff_errors.dart';
import 'tiep_nhan_staff_models.dart';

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

  Future<void> load() async {
    try {
      detail = await _repo.detail(id);
      error = null;
    } catch (e) {
      error = staffErrorText(e);
    }
    if (!_disposed) notifyListeners();
  }

  /// Runs [call], reloads, and returns an error text or null.
  Future<String?> _act(Future<void> Function() call) async {
    busy = true;
    notifyListeners();
    try {
      await call();
      changed = true;
      await load();
      return null;
    } catch (e) {
      return staffErrorText(e);
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<String?> save({String? category, required String content}) =>
      _act(() => _repo.update(id, category: category, content: content));

  Future<String?> close(String result, String note) =>
      _act(() => _repo.close(id, result, note.trim()));

  Future<String?> accept() => _act(() => _repo.acceptTransfer(id));

  Future<String?> giveBack(String reason) =>
      _act(() => _repo.returnTransfer(id, reason.trim()));

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
