import '../models/crm_identity.dart';
import '../services/app_session.dart';
import 'api/auth_api.dart';

/// Password change for the signed-in account. Owns the session side of it:
/// the new token a teacher gets back, the student's second sign-in, and the
/// end of the forced-change flag. Failures surface as the original exception.
class ChangePasswordRepository {
  const ChangePasswordRepository();

  bool get isStudent => AppSession.instance.role == CrmRole.student;
  String? get mssv => AppSession.instance.mssv;
  String get homeRoute => AppSession.instance.homeRoute;

  Future<void> change({required String current, required String next}) async {
    // Teachers and office accounts share POST /auth/change-password.
    if (!isStudent) {
      final freshToken = await AuthApi.changeTeacherPassword(
        currentPassword: current,
        newPassword: next,
      );
      if (freshToken != null) AppSession.instance.emsToken = freshToken;
    } else {
      await AuthApi.changeStudentPassword(
        currentPassword: current,
        newPassword: next,
      );
      await _signInAgainAsStudent(next);
    }
    AppSession.instance.mustChangePassword = false;
    await AppSession.instance.persist();
  }

  /// A student password change ends every older student token (CRM
  /// `lib/student-session-registry.js`) and the old one still carries
  /// must_change_password, so the next request signed the student out right
  /// after "Đổi mật khẩu thành công". Sign in again with the new password,
  /// as the server expects; if that fails the next request asks to sign in.
  Future<void> _signInAgainAsStudent(String password) async {
    final mssv = AppSession.instance.mssv;
    if (mssv == null || mssv.isEmpty) return;
    try {
      AppSession.instance.applyIdentity(
        await AuthApi.studentLogin(mssv, password),
      );
    } catch (_) {}
  }

  Future<void> signOut() => AppSession.instance.clear();
}
