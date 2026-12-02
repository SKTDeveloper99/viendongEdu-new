import 'package:flutter/material.dart';

import '../../data/change_password_repository.dart';
import '../../utils/snack.dart';
import '../../theme/vd_tokens.dart';
import 'change_password_view_model.dart';
import 'widgets/change_password_header.dart';
import 'widgets/password_fields_card.dart';

/// Đổi mật khẩu CRM. Dùng cho CẢ HAI trường hợp:
///  - lối vào "Đổi mật khẩu" bình thường trong app (`forced: false`, mặc định);
///  - đổi mật khẩu BẮT BUỘC ngay sau khi đăng nhập lần đầu, khi
///    `must_change_password` là true (`forced: true` — không có nút back,
///    thành công thì đi thẳng vào app thay vì pop về màn trước).
class ChangePasswordScreen extends StatefulWidget {
  final bool forced;

  /// The password just typed at sign-in (forced change right after it): it
  /// fills "Mật khẩu hiện tại", which is then not asked again.
  final String? currentPassword;

  /// Tests may inject a view model; otherwise the screen owns its own.
  final ChangePasswordViewModel? viewModel;
  const ChangePasswordScreen({
    super.key,
    this.forced = false,
    this.currentPassword,
    this.viewModel,
  });

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _oldCtrl = TextEditingController(text: widget.currentPassword);
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  late final ChangePasswordViewModel _vm;
  late final bool _ownsViewModel;

  bool get _knowsCurrent => (widget.currentPassword ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _vm =
        widget.viewModel ??
        ChangePasswordViewModel(const ChangePasswordRepository());
  }

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    if (_ownsViewModel) _vm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final done = await _vm.submit(
      current: _oldCtrl.text.trim(),
      next: _newCtrl.text.trim(),
    );
    if (!done || !mounted) return;
    showSuccessSnack(context, 'Đổi mật khẩu thành công!');
    if (widget.forced) {
      Navigator.pushReplacementNamed(context, _vm.homeRoute);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _signOut() async {
    await _vm.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Bắt buộc đổi mật khẩu: không cho back ra ngoài trước khi xong.
      canPop: !widget.forced,
      child: Scaffold(
        backgroundColor: context.vd.bg,
        body: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: _vm,
            builder: (context, _) => Column(
              children: [
                ChangePasswordHeader(forced: widget.forced),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Form(key: _formKey, child: _body(context)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final student = _vm.isStudent;
    final loading = _vm.loading;
    return Column(
      children: [
        const SizedBox(height: 8),
        PasswordFieldsCard(
          oldCtrl: _oldCtrl,
          newCtrl: _newCtrl,
          confirmCtrl: _confirmCtrl,
          knowsCurrent: _knowsCurrent,
          student: student,
          mssv: _vm.mssv,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            student
                ? 'Mật khẩu mới: ít nhất 8 ký tự, có cả chữ và '
                      'số, không chứa mã số sinh viên.'
                : 'Mật khẩu mới: ít nhất 8 ký tự, khác mật khẩu '
                      'hiện tại.',
            style: TextStyle(fontSize: 12, color: context.vd.inkMuted),
          ),
        ),
        if (_vm.error != null) ...[
          const SizedBox(height: 12),
          Text(
            _vm.error!,
            style: TextStyle(
              color: context.vd.danger,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: loading ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.vd.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 4,
            ),
            child: loading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: context.vd.onPrimary,
                      strokeWidth: 2.5,
                    ),
                  )
                : Text(
                    'Xác nhận đổi mật khẩu',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.vd.onPrimary,
                    ),
                  ),
          ),
        ),
        // The forced screen has no back: without this a person who landed
        // here by mistake (wrong account, a reset they did not ask for) or
        // who cannot pick a password now had no way out but killing the app,
        // and the next start brought them back here.
        if (widget.forced) ...[
          const SizedBox(height: 8),
          TextButton(
            key: const Key('forced-change-sign-out'),
            onPressed: loading ? null : _signOut,
            child: const Text('Đăng xuất'),
          ),
        ],
      ],
    );
  }
}
