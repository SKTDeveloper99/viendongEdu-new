import 'package:flutter/material.dart';

import '../../core/network/ems_exception.dart';
import '../../theme/vd_tokens.dart';
import '../tiep_nhan_chat/widgets/ticket_chips.dart';
import 'tiep_nhan_models.dart';

const tiepNhanUpdating = 'Tính năng đang được cập nhật, vui lòng thử lại sau.';

/// Vietnamese text for any failure. A 404 means the server is not deployed yet.
String tiepNhanErrorText(Object e) {
  if (e is EmsException) {
    if (e.statusCode == 404 || e.statusCode == 405) return tiepNhanUpdating;
    return e.message;
  }
  return 'Không kết nối được máy chủ. Vui lòng thử lại.';
}

void tiepNhanSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

String _two(int n) => n.toString().padLeft(2, '0');

/// `HH:mm dd/MM`.
String tiepNhanTime(DateTime? t) => t == null
    ? ''
    : '${_two(t.hour)}:${_two(t.minute)} ${_two(t.day)}/${_two(t.month)}';

/// Category keys the server stores (LAW T-78) → the label a student reads.
const tiepNhanCategories = {
  'giay_to': 'Giấy tờ',
  'hoc_phi': 'Học phí',
  'diem': 'Điểm',
  'chuyen_lop': 'Chuyển lớp / ngành',
  'ho_so_nhap_hoc': 'Hồ sơ nhập học',
  'khieu_nai': 'Khiếu nại',
  'hoi_dap': 'Hỏi đáp',
  'khac': 'Việc khác',
};

String tiepNhanTitle(TiepNhanTicket t) {
  final c = t.category;
  if (c == null || c.isEmpty) return 'Đang chờ ghi việc';
  return tiepNhanCategories[c] ?? c;
}

String tiepNhanCloseResult(String? r) => switch (r) {
  'resolved' => 'Đã giải quyết',
  'not_resolved' => 'Chưa giải quyết được',
  'referred' => 'Chuyển bộ phận khác',
  _ => '',
};

/// Blue "Đang chuyển cho X" line, shown only while a transfer is pending.
class TiepNhanTransferLine extends StatelessWidget {
  final TiepNhanTicket ticket;
  const TiepNhanTransferLine(this.ticket, {super.key});

  @override
  Widget build(BuildContext context) {
    final name = ticket.transferTo;
    if (name == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Đang chuyển cho $name',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: context.vd.info,
        ),
      ),
    );
  }
}

/// Status chip label and colours of a ticket.
class TiepNhanStatusChip extends StatelessWidget {
  final TiepNhanTicket ticket;
  const TiepNhanStatusChip(this.ticket, {super.key});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final v2 = ticket.v2;
    if (v2 != null && !ticket.needsConfirmation) {
      return TicketPhaseChip(v2, student: true);
    }
    final (label, fg, bg) = ticket.needsConfirmation
        ? ('Chờ bạn xác nhận', vd.warning, vd.warningSoft)
        : ticket.isClosed
        ? ('Đã đóng', vd.inkMuted, vd.surfaceAlt)
        : ('Đang xử lý', vd.info, vd.infoSoft);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// Scaffold body used while a screen loads, fails or has nothing to show.
class TiepNhanMessage extends StatelessWidget {
  final String text;
  final VoidCallback? onRetry;
  const TiepNhanMessage(this.text, {super.key, this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.vd.inkMuted),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Thử lại')),
          ],
        ],
      ),
    ),
  );
}
