import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../chat_models.dart';

enum ChipTone { success, info, warning, danger, muted }

class TicketChip extends StatelessWidget {
  final String label;
  final ChipTone tone;
  final IconData? icon;
  const TicketChip(this.label, this.tone, {super.key, this.icon});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final (fg, bg) = switch (tone) {
      ChipTone.success => (vd.success, vd.successSoft),
      ChipTone.info => (vd.info, vd.infoSoft),
      ChipTone.warning => (vd.warning, vd.warningSoft),
      ChipTone.danger => (vd.danger, vd.dangerSoft),
      ChipTone.muted => (vd.inkMuted, vd.surfaceAlt),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            if (icon != null)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(icon, size: 14, color: fg),
                ),
              ),
            TextSpan(text: label),
          ],
        ),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// The chip of a v2 ticket, worded for the student or for staff.
class TicketPhaseChip extends StatelessWidget {
  final TiepNhanV2 v2;
  final bool student;
  const TicketPhaseChip(this.v2, {super.key, required this.student});

  @override
  Widget build(BuildContext context) => switch (v2.phase) {
    'waiting_student' => TicketChip(
      student ? 'Chờ bạn xác nhận' : 'Chờ SV xác nhận',
      ChipTone.info,
    ),
    'done' => const TicketChip('Đã xong', ChipTone.success),
    'moved' => const TicketChip(
      'Đã chuyển sang Hỏi nhà trường',
      ChipTone.muted,
    ),
    'cancelled' => const TicketChip('Đã hủy', ChipTone.muted),
    'admin_closed' => const TicketChip('Nhà trường đã đóng', ChipTone.muted),
    _ when !v2.isKnown => const TicketChip('Chỉ xem', ChipTone.muted),
    // A ticket with a chat was opened by a real code meeting.
    _ when v2.chat != null => const TicketChip(
      'Đã gặp',
      ChipTone.success,
      icon: Icons.handshake_outlined,
    ),
    _ => const TicketChip('Đang mở', ChipTone.warning),
  };
}
