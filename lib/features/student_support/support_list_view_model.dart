import 'package:flutter/foundation.dart';

import '../../core/network/ems_exception.dart';
import '../../data/student_support_repository.dart';
import '../../models/support_request.dart';
import '../../services/app_session.dart';

/// The open requests this person answers.
class SupportListViewModel extends ChangeNotifier {
  final StudentSupportRepository _repo;
  SupportListViewModel(this._repo);

  List<SupportRequest> requests = const [];

  /// The list could not be read. Not set when the server has the feature off.
  bool failed = false;
  bool _disposed = false;
  int _request = 0;

  bool get hasContent => failed || requests.isNotEmpty;

  Future<void> refresh() async {
    final request = ++_request;
    try {
      final rows = await _repo.ongoing();
      if (_disposed || request != _request) return;
      // A manager is sent everyone's requests; keep only their own here.
      final me = AppSession.instance.userId;
      requests = me == null
          ? rows
          : rows.where((r) => r.ownerUserId == me).toList();
      failed = false;
    } catch (e) {
      if (_disposed || request != _request) return;
      failed = !(e is EmsException && e.statusCode == 404);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
