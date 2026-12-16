import 'package:flutter/material.dart';

import '../../theme/vd_tokens.dart';

/// The foot of a gate form: the refusal line, the send button and the
/// "Để sau" / "Đóng" button (null [skipLabel] = this gate cannot be put off).
class GateFormBottomBar extends StatelessWidget {
  final String? problem;
  final bool sending;
  final bool busy;

  /// A field this build cannot show: sending is impossible.
  final bool blocked;
  final String button;
  final String? skipLabel;
  final VoidCallback onSubmit;
  final VoidCallback onSkip;

  const GateFormBottomBar({
    super.key,
    required this.problem,
    required this.sending,
    required this.busy,
    required this.blocked,
    required this.button,
    required this.skipLabel,
    required this.onSubmit,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (problem != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                problem!,
                key: const Key('gate-problem'),
                textAlign: TextAlign.center,
                style: TextStyle(color: vd.danger),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('gate-submit'),
              onPressed: blocked || sending || busy ? null : onSubmit,
              style: FilledButton.styleFrom(
                backgroundColor: vd.primary,
                foregroundColor: vd.onPrimary,
                minimumSize: const Size.fromHeight(48),
              ),
              child: sending
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: vd.onPrimary,
                      ),
                    )
                  : Text(button),
            ),
          ),
          if (skipLabel != null)
            TextButton(
              key: const Key('gate-skip'),
              onPressed: onSkip,
              child: Text(skipLabel!),
            ),
        ],
      ),
    );
  }
}
