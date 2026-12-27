import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';

class ChangePasswordHeader extends StatelessWidget {
  final bool forced;
  const ChangePasswordHeader({super.key, required this.forced});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 48, 16, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [context.vd.primary, context.vd.primaryGlow],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Row(
        children: [
          if (!forced)
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Icon(
                Icons.arrow_back_ios,
                color: context.vd.onPrimary,
                size: 20,
              ),
            ),
          if (!forced) const SizedBox(width: 8),
          Text(
            forced ? 'Vui lòng đổi mật khẩu' : 'Đổi mật khẩu',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: context.vd.onPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
