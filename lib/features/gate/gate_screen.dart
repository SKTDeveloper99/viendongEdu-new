import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../components/vd_brand_lockup.dart';
import '../../theme/vd_motion.dart';
import '../../theme/vd_tokens.dart';

/// Full-screen "Việc phải làm trước". A `hard` gate cannot be skipped; a
/// `soft` gate also offers "Để sau" (hides it for this app session).
class GateScreen extends StatelessWidget {
  final Map<String, dynamic> gate;
  final VoidCallback onConfirm;
  final VoidCallback onSkip;
  final VoidCallback onLogout;

  const GateScreen({
    super.key,
    required this.gate,
    required this.onConfirm,
    required this.onSkip,
    required this.onLogout,
  });

  String _text(String key, [String fallback = '']) {
    final v = '${gate[key] ?? ''}'.trim();
    return v.isEmpty ? fallback : v;
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final soft = gate['mode'] == 'soft';
    // Dark status-bar text: the gate sits on the light page background.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: vd.bg,
          body: SafeArea(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: VdMotion.of(context).standard,
              curve: VdMotion.curve,
              builder: (_, t, child) => Opacity(opacity: t, child: child),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: onLogout,
                      child: Text(
                        'Đăng xuất',
                        style: TextStyle(color: vd.inkMuted, fontSize: 13),
                      ),
                    ),
                  ),
                  const VdBrandLockup(crestSize: 72),
                  const SizedBox(height: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _text('title', 'Việc phải làm trước'),
                            style: TextStyle(
                              color: vd.ink,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _text('body'),
                            style: TextStyle(
                              color: vd.ink,
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: onConfirm,
                            style: FilledButton.styleFrom(
                              backgroundColor: vd.primary,
                              foregroundColor: vd.onPrimary,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            child: Text(_text('button', 'Tôi đã đọc')),
                          ),
                        ),
                        if (soft)
                          TextButton(
                            onPressed: onSkip,
                            child: const Text('Để sau'),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
