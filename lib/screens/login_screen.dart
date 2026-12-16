import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kDebugMode, TargetPlatform;
import 'package:flutter/material.dart';

import '../models/crm_identity.dart';
import '../services/crm_api_service.dart';
import '../core/remote/app_settings_loader.dart';
import '../services/app_session.dart';
import '../services/notification_service.dart';
import '../services/saved_login.dart';
import '../services/startup_pace.dart';
import '../features/change_password/change_password_screen.dart';
import 'forgot_password_screen.dart';
import '../data/api/auth_api.dart';
import '../theme/vd_tokens.dart';
import '../components/vd_brand_lockup.dart';

/// Đăng nhập CHỈ qua CRM (EMS) kể từ 6.1.0 — không còn đăng nhập IMS, không
/// còn đối chiếu token. Học viên: MSSV + mật khẩu (mặc định = MSSV). Giảng
/// viên: mã giáo viên + mật khẩu (mặc định = mã giáo viên).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _idCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  CrmRole _role = CrmRole.student;

  /// "Lưu mật khẩu trên máy này": kept in the phone's keychain, not in prefs.
  bool _remember = false;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final saved = await SavedLoginStore.load();
    if (!mounted || saved == null) return;
    // Do not overwrite what the person already started typing.
    if (_idCtrl.text.isNotEmpty || _passCtrl.text.isNotEmpty) return;
    setState(() {
      _role = saved.role == 'student' ? CrmRole.student : CrmRole.teacher;
      _idCtrl.text = saved.login;
      _passCtrl.text = saved.password;
      _remember = true;
    });
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  String get _idLabel => _role == CrmRole.student
      ? 'Mã số sinh viên (MSSV)'
      : 'Tên đăng nhập Viva hoặc mã GV';

  Future<void> _login() async {
    final loginId = _idCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    if (loginId.isEmpty || pass.isEmpty) {
      _showError('Vui lòng nhập tài khoản và mật khẩu.');
      return;
    }

    setState(() => _loading = true);

    try {
      final CrmIdentity identity;
      if (_role == CrmRole.student) {
        identity = await AuthApi.studentLogin(loginId, pass);
      } else {
        await Future.delayed(StartupPace.forAccount(loginId, windowMs: 700));
        // Đăng nhập trước; thiết bị nhận thông báo đăng ký sau ở nền.
        identity = await AuthApi.appLogin(
          loginId,
          pass,
          platform: defaultTargetPlatform == TargetPlatform.iOS
              ? 'ios'
              : defaultTargetPlatform == TargetPlatform.android
              ? 'android'
              : 'web',
        );
      }

      AppSession.instance.applyIdentity(identity);
      await AppSession.instance.persist();
      // A forced password change makes this password stale at once: keep
      // nothing then. Otherwise keep it only when the person ticked the box.
      if (_remember && !identity.mustChangePassword) {
        await SavedLoginStore.save(
          SavedLogin(
            _role == CrmRole.student ? 'student' : 'staff',
            loginId,
            pass,
          ),
        );
      } else {
        await SavedLoginStore.clear();
      }
      unawaited(AppSettingsLoader.refresh());

      // Đăng ký token FCM lên CRM (học viên: /v1/student/board/devices bên
      // dưới; giảng viên: đã gửi trong body đăng nhập ở trên, đây chỉ ghi
      // nhớ danh tính để onTokenRefresh còn đăng ký lại được — xem
      // NotificationService._postToken). Một sự cố Firebase/mạng ở đây
      // không được phép chặn đăng nhập (cùng nguyên tắc với
      // AppSession._refreshEmsTokenOnce trước đây).
      if (identity.notificationId.isNotEmpty) {
        try {
          NotificationService.instance.registerToken(
            identity.notificationId,
            mssv: identity.loginId,
            hoTen: identity.fullName,
          );
        } catch (_) {}
      }

      if (!mounted) return;

      if (identity.mustChangePassword) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) =>
                ChangePasswordScreen(forced: true, currentPassword: pass),
          ),
        );
        return;
      }

      Navigator.pushReplacementNamed(context, AppSession.instance.homeRoute);
    } on EmsException catch (e) {
      // The server refused the saved password: it is no longer right.
      if (e.statusCode == 401 && _remember) {
        await SavedLoginStore.clear();
        if (mounted) setState(() => _remember = false);
      }
      _showError(e.message);
    } catch (e) {
      _showError('Đã có lỗi xảy ra. Thử lại sau.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openForgotPassword() async {
    final mssv = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(initialMssv: _idCtrl.text.trim()),
      ),
    );
    if (!mounted || mssv == null) return;
    setState(() {
      _idCtrl.text = mssv;
      _passCtrl.clear();
    });
  }

  void _showError(String msg) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.error_outline, color: context.vd.accent),
            SizedBox(width: 8),
            Text('Đăng nhập thất bại', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Text(msg),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Thử lại', style: TextStyle(color: context.vd.accent)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.vd.surface,
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 60),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Biểu trưng ──
              const Center(child: VdBrandLockup(crestSize: 104)),
              const SizedBox(height: 32),

              // ── Vai trò: Sinh viên / Giảng viên ──
              Container(
                decoration: BoxDecoration(
                  color: context.vd.accentSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    Expanded(
                      child: _RoleTab(
                        label: 'Sinh viên',
                        selected: _role == CrmRole.student,
                        enabled: !_loading,
                        onTap: () => setState(() => _role = CrmRole.student),
                      ),
                    ),
                    Expanded(
                      child: _RoleTab(
                        label: 'Cán bộ, GV',
                        selected: _role == CrmRole.teacher,
                        enabled: !_loading,
                        onTap: () => setState(() => _role = CrmRole.teacher),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Tài khoản ──
              SizedBox(
                height: 48,
                child: TextField(
                  key: ValueKey(_role),
                  controller: _idCtrl,
                  keyboardType: TextInputType.text,
                  // A sign-in name is never a word: no autocorrect ("tthai"
                  // became "Thai" on iOS), no capitals, no suggestions.
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.none,
                  textInputAction: TextInputAction.next,
                  enabled: !_loading,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: context.vd.accentSoft,
                    labelText: _idLabel,
                    labelStyle: TextStyle(color: context.vd.accent),
                    prefixIcon: Icon(Icons.person, color: context.vd.accent),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Mật khẩu ──
              SizedBox(
                height: 48,
                child: TextField(
                  controller: _passCtrl,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  enabled: !_loading,
                  onSubmitted: (_) => _login(),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: context.vd.accentSoft,
                    labelText: 'Mật khẩu',
                    labelStyle: TextStyle(color: context.vd.accent),
                    prefixIcon: Icon(Icons.lock, color: context.vd.accent),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility_off : Icons.visibility,
                        color: context.vd.accent,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                  ),
                ),
              ),
              // ── Lưu mật khẩu trên máy này (keychain) ──
              CheckboxListTile(
                key: const Key('remember-password'),
                value: _remember,
                onChanged: _loading
                    ? null
                    : (v) => setState(() => _remember = v ?? false),
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: context.vd.primary,
                title: Text(
                  'Lưu mật khẩu trên máy này',
                  style: TextStyle(color: context.vd.ink, fontSize: 14),
                ),
              ),
              // ── Quên mật khẩu: CHỈ học viên (LAW P-51, đề xuất) ──
              if (_role == CrmRole.student)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('forgot-password-link'),
                    onPressed: _loading ? null : _openForgotPassword,
                    child: Text(
                      'Quên mật khẩu?',
                      style: TextStyle(color: context.vd.accent),
                    ),
                  ),
                )
              else
                const SizedBox(height: 16),
              const SizedBox(height: 16),

              // ── Nút đăng nhập ──
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _loading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.vd.primary,
                    disabledBackgroundColor: context.vd.accent.withValues(
                      alpha: 0.6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 6,
                  ),
                  child: _loading
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: context.vd.onPrimary,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          'Đăng nhập',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.vd.onPrimary,
                          ),
                        ),
                ),
              ),

              // Cửa chạy thử CHỈ Ở BẢN DEBUG: mở thẳng màn hình điểm danh giáo
              // viên bằng token EMS đã đăng nhập, để kiểm tra luồng giáo viên
              // mà không cần rời trang. Bản release (kDebugMode = false) cắt
              // bỏ hoàn toàn nút này.
              if (kDebugMode &&
                  AppSession.instance.emsToken != null &&
                  AppSession.instance.emsToken!.isNotEmpty) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.pushNamed(context, '/ems_attendance_gv'),
                  icon: const Icon(Icons.fact_check_outlined, size: 18),
                  label: const Text('Chạy thử · Điểm danh giảng viên'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.vd.primary,
                    minimumSize: const Size.fromHeight(46),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleTab extends StatelessWidget {
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _RoleTab({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? context.vd.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: selected ? context.vd.onPrimary : context.vd.accent,
          ),
        ),
      ),
    );
  }
}
