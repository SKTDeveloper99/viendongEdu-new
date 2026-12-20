import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/tiep_nhan_staff_repository.dart';
import 'tiep_nhan_staff_errors.dart';
import 'tiep_nhan_staff_models.dart';

/// "Mã của tôi": a rotating code, polled every 2 s while [active].
class TiepNhanCodeViewModel extends ChangeNotifier {
  final TiepNhanStaffRepository _repo;
  TiepNhanCodeViewModel(this._repo);

  StaffCode? code;
  String? error;
  bool noRight = false;

  /// Set when a student used the code; cleared by [dismissScanned].
  StaffTicket? scanned;
  bool _active = false;
  bool _busy = false;
  bool _polling = false;
  bool _disposed = false;
  Timer? _tick;
  int _ticks = 0;

  /// Seconds left on the code and the fraction of its life that remains.
  Duration get left =>
      code == null ? Duration.zero : code!.expiresAt.difference(DateTime.now());
  double get fraction => code == null
      ? 0
      : (left.inMilliseconds / (code!.ttlSeconds * 1000)).clamp(0.0, 1.0);

  /// Start or stop polling and renewing. Call with false when the screen is
  /// not visible (other tab, other screen on top, app in background).
  void setActive(bool v) {
    if (_active == v) return;
    _active = v;
    _tick?.cancel();
    _tick = null;
    if (!v || noRight) return;
    if (code == null || left.isNegative) renew();
    _ticks = 0;
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) => _onTick());
  }

  void _onTick() {
    if (_disposed || !_active) return;
    if (code == null || !DateTime.now().isBefore(code!.expiresAt)) {
      renew();
      return;
    }
    _ticks++;
    if (_ticks % 4 == 0) _poll();
    notifyListeners();
  }

  Future<void> renew() async {
    if (_busy || noRight) return;
    _busy = true;
    try {
      final c = await _repo.newCode();
      if (_disposed) return;
      code = c;
      error = null;
    } catch (e) {
      if (_disposed) return;
      code = null;
      if (staffIsNoRight(e)) {
        noRight = true;
        _tick?.cancel();
      }
      error = staffErrorText(e);
    } finally {
      _busy = false;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _poll() async {
    final c = code;
    if (c == null || _polling) return;
    _polling = true;
    try {
      final st = await _repo.codeStatus(c.code);
      if (_disposed || !_active) return;
      if (st.used && st.ticket != null) {
        scanned = st.ticket;
        code = null;
        notifyListeners();
        renew();
      } else if (st.expired) {
        renew();
      }
    } catch (_) {
      // A failed poll is retried 2 s later.
    } finally {
      _polling = false;
    }
  }

  void dismissScanned() {
    scanned = null;
    notifyListeners();
  }

  /// "Không phải SV này". Returns an error text, or null on success.
  Future<String?> notThisStudent() async {
    final t = scanned;
    if (t == null) return null;
    try {
      await _repo.notThisStudent(t.id);
      scanned = null;
      notifyListeners();
      return null;
    } catch (e) {
      return staffErrorText(e);
    }
  }

  /// A student's own 6-digit code typed by staff. Returns the ticket or sets
  /// [typedError].
  String? typedError;
  bool typing = false;

  Future<StaffTicket?> useStudentCode(String digits) async {
    typing = true;
    typedError = null;
    notifyListeners();
    try {
      return await _repo.studentCode(digits);
    } catch (e) {
      typedError = staffErrorText(e);
      return null;
    } finally {
      typing = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _tick?.cancel();
    super.dispose();
  }
}
