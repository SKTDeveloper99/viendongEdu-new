import 'package:flutter/foundation.dart';

import '../../core/network/ems_exception.dart';
import '../../data/change_password_repository.dart';

/// State of the change-password form: whether a request is running and the
/// server's refusal, if any. Navigation and snackbars stay in the screen.
class ChangePasswordViewModel extends ChangeNotifier {
  final ChangePasswordRepository _repository;
  ChangePasswordViewModel(this._repository);

  bool _loading = false;
  bool _disposed = false;

  /// Server refusal, shown above the button (a top snackbar hides behind
  /// the keyboard — owner report 2026-10-14).
  String? _error;

  bool get loading => _loading;
  String? get error => _error;
  bool get isStudent => _repository.isStudent;
  String? get mssv => _repository.mssv;
  String get homeRoute => _repository.homeRoute;

  /// True when the password was changed.
  Future<bool> submit({required String current, required String next}) async {
    _loading = true;
    _error = null;
    _notify();
    try {
      await _repository.change(current: current, next: next);
      return true;
    } on EmsException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Không kết nối được máy chủ. Vui lòng thử lại.';
    } finally {
      _loading = false;
      _notify();
    }
    return false;
  }

  /// Leaves the forced change by signing out; the server still asks for a
  /// new password at the next sign-in. The button stays disabled afterwards.
  Future<void> signOut() async {
    _loading = true;
    _notify();
    await _repository.signOut();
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
