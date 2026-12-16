import 'package:flutter/material.dart';

import '../theme/vd_tokens.dart';

/// "Lưu mật khẩu trên máy này": the tick under the password field. Ticked =
/// the sign-in is kept in the phone's keychain (services/saved_login.dart).
class LoginRememberTile extends StatelessWidget {
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const LoginRememberTile({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => CheckboxListTile(
    key: const Key('remember-password'),
    value: value,
    onChanged: enabled ? (v) => onChanged(v ?? false) : null,
    contentPadding: EdgeInsets.zero,
    dense: true,
    controlAffinity: ListTileControlAffinity.leading,
    activeColor: context.vd.primary,
    title: Text(
      'Lưu mật khẩu trên máy này',
      style: TextStyle(color: context.vd.ink, fontSize: 14),
    ),
  );
}
