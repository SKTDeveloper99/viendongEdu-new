import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../tiep_nhan_staff_models.dart';

/// "Vừa quét": the student who just used the code, to confirm or reject.
class StaffScannedCard extends StatelessWidget {
  final StaffTicket ticket;
  final VoidCallback onYes;
  final VoidCallback onNo;
  const StaffScannedCard({
    super.key,
    required this.ticket,
    required this.onYes,
    required this.onNo,
  });

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: vd.successSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: vd.success),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Vừa quét: ${ticket.studentName} · ${ticket.mssv} · '
            '${ticket.classCode}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: vd.ink,
            ),
          ),
          if (ticket.v2?.chat != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Phiếu ${ticket.ticketNo} đã mở. Hai bên nhắn tin được từ bây '
                'giờ.',
                style: TextStyle(color: vd.ink),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: onYes,
            child: const Text('Đúng người, mở phiếu'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: onNo,
            child: const Text('Không phải SV này'),
          ),
        ],
      ),
    );
  }
}
