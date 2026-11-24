import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../attendance_outbox.dart';

/// "N chờ gửi": how many attendance drafts are queued on this phone, and
/// "N bị từ chối" for background sends the server refused. Renders nothing
/// when there are none.
class PendingSendBadge extends StatelessWidget {
  const PendingSendBadge({super.key, this.outbox});

  /// Tests may inject an outbox; the app uses the shared one.
  final AttendanceOutbox? outbox;

  @override
  Widget build(BuildContext context) {
    final box = outbox ?? AttendanceOutbox.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([box.pendingCount, box.refused]),
      builder: (context, _) {
        final n = box.pendingCount.value;
        final held = box.refused.value.length;
        if (n <= 0 && held <= 0) return const SizedBox.shrink();
        final t = context.vd;
        // A refusal outranks the queue: the teacher must open that session.
        final refusedNow = held > 0;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: refusedNow ? t.dangerSoft : t.warningSoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            refusedNow
                ? '$held bị từ chối${n > 0 ? ' · $n chờ gửi' : ''}'
                : '$n chờ gửi',
            style: TextStyle(
              fontSize: 11,
              color: refusedNow ? t.danger : t.warning,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
    );
  }
}
