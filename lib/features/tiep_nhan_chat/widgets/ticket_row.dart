import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan/tiep_nhan_models.dart';
import '../../tiep_nhan/tiep_nhan_ui.dart';
import '../chat_models.dart';
import 'ticket_chips.dart';

/// A v2 ticket in the Hỏi nhà trường list.
class TicketRow extends StatelessWidget {
  final TiepNhanTicket ticket;
  final VoidCallback onTap;
  const TicketRow({super.key, required this.ticket, required this.onTap});

  static String _day(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}';

  String _preview(TiepNhanV2 v2) {
    final closed = ticket.closedAt;
    if (v2.phase == 'admin_closed') return 'Nhà trường đã đóng phiếu này.';
    if (v2.isWaiting) {
      final on = closed == null ? '' : ' ${_day(closed)}';
      return '${ticket.staffName} báo đã xong$on. Đúng không?';
    }
    if (v2.phase == 'done' && closed != null) {
      final used = v2.chat?.used ?? 0;
      return [
        if (used > 0) '$used tin nhắn',
        'đóng ${_day(closed)}',
      ].join(' · ');
    }
    final last = v2.chat?.last;
    if (last != null) {
      return '${last.fromStudent ? 'Bạn' : ticket.staffName}: ${last.body}';
    }
    return tiepNhanTime(ticket.when);
  }

  @override
  Widget build(BuildContext context) {
    final v2 = ticket.v2!;
    final unread = v2.chat?.unread ?? 0;
    return Card(
      child: ListTile(
        title: Text(
          [
            ticket.staffName,
            if (ticket.category != null) tiepNhanTitle(ticket),
          ].where((s) => s.isNotEmpty).join(' · '),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_preview(v2), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                TiepNhanStatusChip(ticket),
                if (v2.isOpen && v2.chat != null && !ticket.needsConfirmation)
                  const TicketChip('Đang mở', ChipTone.warning),
                if (unread > 0) TicketChip('$unread tin mới', ChipTone.info),
              ],
            ),
          ],
        ),
        trailing: Icon(Icons.chevron_right, color: context.vd.inkMuted),
        onTap: onTap,
      ),
    );
  }
}
