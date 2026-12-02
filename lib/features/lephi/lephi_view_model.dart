import 'package:flutter/foundation.dart';

import '../../core/network/ems_exception.dart';
import '../../data/lephi_repository.dart';
import '../../models/crm_money_fees.dart';

/// State of the "Lệ phí" screen: the fees exactly as the server sent them.
class LePhiViewModel extends ChangeNotifier {
  final LePhiRepository _repository;
  LePhiViewModel(this._repository);

  CrmFeesResponse? _data;
  bool _loading = true;
  String? _error;
  Object? _authError;
  bool _disposed = false;

  CrmFeesResponse? get data => _data;
  bool get loading => _loading;
  String? get error => _error;

  /// Set after a 401: the view signs out (loading stays on meanwhile).
  Object? get authError => _authError;

  Future<void> load() async {
    _loading = true;
    _error = null;
    _authError = null;
    _notify();
    try {
      final data = await _repository.fees();
      if (_disposed) return;
      _data = data;
      _loading = false;
    } catch (e) {
      if (_disposed) return;
      if (e is EmsException && e.statusCode == 401) {
        _authError = e;
      } else {
        _loading = false;
        _error = crmErrorMessage(e);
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
    super.dispose();
  }
}
