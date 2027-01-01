import 'package:flutter/foundation.dart';

import '../../core/network/ems_exception.dart';
import '../../data/admissions_test_repository.dart';

class AdmissionsViewModel extends ChangeNotifier {
  AdmissionsViewModel(this._repository);
  final AdmissionsTestRepository _repository;

  static bool allowed(Map<String, dynamic>? me) {
    final caps = me?['permissions'];
    final grants = caps is Map ? caps['permissions'] : null;
    return grants is List && grants.contains('tuyensinh:test');
  }

  AdmissionsSnapshot? data;
  String? error;
  bool busy = false;
  bool denied = false;
  bool _disposed = false;
  bool get canWrite => !busy && !denied && data != null && error == null;

  Future<void> refresh() => _run();
  Future<void> claim(String id) => _run(() => _repository.claim(id));
  Future<void> admit(String id, String system) =>
      _run(() => _repository.admit(id, system));
  Future<void> credit(String id, String adviser) =>
      _run(() => _repository.credit(id, adviser));

  // A lost POST response is ambiguous. Never replay it. Require a fresh
  // server snapshot before making another decision on this screen.
  Future<void> _run([Future<void> Function()? write]) async {
    if (_disposed || busy || denied || (write != null && !canWrite)) return;
    busy = true;
    notifyListeners();
    bool acknowledged = false;
    try {
      if (write != null) {
        await write();
        acknowledged = true;
        if (_disposed) return;
      }
      data = await _repository.load();
      error = null;
    } catch (e) {
      final status = e is EmsException ? e.statusCode : null;
      denied = status == 401 || status == 403;
      data = null;
      error = switch (status) {
        401 => 'Vui lòng đăng nhập lại.',
        403 => 'Bạn không có quyền sử dụng Tuyển sinh TEST.',
        409 => 'Hồ sơ đã thay đổi. Vui lòng tải lại.',
        _ when acknowledged => 'Đã lưu. Tải lại để xem kết quả.',
        _ when write != null =>
          'Chưa xác nhận kết quả. Hãy tải lại trước khi tiếp tục.',
        _ => 'Không tải được dữ liệu tuyển sinh.',
      };
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
