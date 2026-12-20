import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../tiep_nhan_staff_models.dart';

/// Pending transfer: who it goes to, and "Nhận phiếu" / "Trả lại" when the
/// signed-in person is the one it was sent to.
class StaffTransferBar extends StatelessWidget {
  final StaffTicket ticket;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onReturn;
  const StaffTransferBar({
    super.key,
    required this.ticket,
    required this.busy,
    required this.onAccept,
    required this.onReturn,
  });

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final to = ticket.transferTo;
    if (to == null && !ticket.canAnswerTransfer) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: vd.infoSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            ticket.canAnswerTransfer
                ? 'Phiếu này được chuyển cho bạn.'
                : 'Đang chuyển cho $to.',
            style: TextStyle(fontWeight: FontWeight.w700, color: vd.info),
          ),
          if (ticket.transferNote != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(ticket.transferNote!),
            ),
          if (ticket.canAnswerTransfer) ...[
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
              onPressed: busy ? null : onAccept,
              child: const Text('Nhận phiếu'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
              onPressed: busy ? null : onReturn,
              child: const Text('Trả lại'),
            ),
          ],
        ],
      ),
    );
  }
}
