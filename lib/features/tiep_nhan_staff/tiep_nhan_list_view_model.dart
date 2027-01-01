import 'package:flutter/foundation.dart';

import '../../data/tiep_nhan_staff_repository.dart';
import 'tiep_nhan_staff_errors.dart';
import 'tiep_nhan_staff_models.dart';

/// "Phiếu": open / incoming-transfer / closed lists.
class TiepNhanListViewModel extends ChangeNotifier {
  final TiepNhanStaffRepository _repo;
  TiepNhanListViewModel(this._repo);

  /// Server `status` values in the order of the segments.
  static const filters = ['open', 'incoming', 'closed'];

  int filterIndex = 0;
  List<StaffTicket>? tickets;
  int incomingCount = 0;
  String? error;
  bool noRight = false;
  bool loading = false;
  bool _disposed = false;
  int _request = 0;

  void select(int i) {
    if (i == filterIndex) return;
    filterIndex = i;
    tickets = null;
    notifyListeners();
    refresh();
  }

  Future<void> refresh() async {
    final request = ++_request;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final rows = await _repo.mine(filters[filterIndex]);
      if (_disposed || request != _request) return;
      // Chat v2 is filed by phase: a ticket still waiting for the student
      // is the owner's work, never a closed one.
      tickets = filters[filterIndex] == 'closed'
          ? rows
                .where((t) => t.v2 == null || !(t.v2!.isOpen || t.v2!.isWaiting))
                .toList()
          : rows;
      if (filterIndex == 1) incomingCount = rows.length;
      noRight = false;
    } catch (e) {
      if (_disposed || request != _request) return;
      noRight = staffIsNoRight(e);
      error = staffErrorText(e);
    }
    loading = false;
    notifyListeners();
    if (filterIndex != 1 && !noRight) _loadIncomingCount();
  }

  Future<void> _loadIncomingCount() async {
    try {
      final rows = await _repo.mine('incoming');
      if (_disposed || rows.length == incomingCount) return;
      incomingCount = rows.length;
      notifyListeners();
    } catch (_) {
      // The badge is a hint; keep the old number.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
