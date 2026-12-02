import 'package:flutter/material.dart';

import '../../../core/password_policy.dart';
import '../../../theme/vd_tokens.dart';
import 'pass_field.dart';

/// The white card with the (up to) three password fields. The show/hide
/// toggles are pure view state, so they live here.
class PasswordFieldsCard extends StatefulWidget {
  final TextEditingController oldCtrl;
  final TextEditingController newCtrl;
  final TextEditingController confirmCtrl;

  /// True when the current password was typed at sign-in and is not asked.
  final bool knowsCurrent;
  final bool student;
  final String? mssv;

  const PasswordFieldsCard({
    super.key,
    required this.oldCtrl,
    required this.newCtrl,
    required this.confirmCtrl,
    required this.knowsCurrent,
    required this.student,
    required this.mssv,
  });

  @override
  State<PasswordFieldsCard> createState() => _PasswordFieldsCardState();
}

class _PasswordFieldsCardState extends State<PasswordFieldsCard> {
  bool _showOld = false;
  bool _showNew = false;
  bool _showConfirm = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.vd.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: context.vd.shadow,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          if (!widget.knowsCurrent) ...[
            PassField(
              controller: widget.oldCtrl,
              label: 'Mật khẩu hiện tại',
              show: _showOld,
              onToggle: () => setState(() => _showOld = !_showOld),
              validator: (v) => (v == null || v.isEmpty)
                  ? 'Vui lòng nhập mật khẩu hiện tại.'
                  : null,
            ),
            const SizedBox(height: 16),
          ],
          PassField(
            controller: widget.newCtrl,
            label: 'Mật khẩu mới',
            show: _showNew,
            onToggle: () => setState(() => _showNew = !_showNew),
            validator: (v) {
              return newPasswordProblem(
                v ?? '',
                current: widget.oldCtrl.text.trim(),
                mssv: widget.mssv,
                student: widget.student,
              );
            },
          ),
          const SizedBox(height: 16),
          PassField(
            controller: widget.confirmCtrl,
            label: 'Xác nhận mật khẩu mới',
            show: _showConfirm,
            onToggle: () => setState(() => _showConfirm = !_showConfirm),
            validator: (v) {
              if (v == null || v.isEmpty) {
                return 'Vui lòng xác nhận mật khẩu mới.';
              }
              if (v != widget.newCtrl.text) {
                return 'Vui lòng nhập lại mật khẩu xác nhận cho khớp';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }
}
