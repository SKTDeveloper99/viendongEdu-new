import 'package:flutter/material.dart';

import '../../core/crm_web/crm_web_target.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_staff_models.dart';

void staffSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

String _two(int n) => n.toString().padLeft(2, '0');

/// `HH:mm dd/MM`.
String staffTime(DateTime? t) => t == null
    ? ''
    : '${_two(t.hour)}:${_two(t.minute)} ${_two(t.day)}/${_two(t.month)}';

/// Small coloured chip for the trust of a ticket.
class StaffTrustChip extends StatelessWidget {
  final StaffTicket ticket;
  const StaffTrustChip(this.ticket, {super.key});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final (fg, bg) = switch (ticket.trust) {
      'verified' => (vd.success, vd.successSoft),
      'manual_confirmed' => (vd.info, vd.infoSoft),
      'disputed' => (vd.danger, vd.dangerSoft),
      _ => (vd.warning, vd.warningSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        ticket.trustLabel,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// Centered message used for loading failures and empty states.
class StaffMessage extends StatelessWidget {
  final String text;
  final IconData? icon;
  final VoidCallback? onRetry;
  const StaffMessage(this.text, {super.key, this.icon, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 40, color: vd.inkFaint),
              const SizedBox(height: 12),
            ],
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: vd.inkMuted, fontSize: 16),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(120, 48),
                ),
                onPressed: onRetry,
                child: const Text('Thử lại'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Opens the Viva web page of Tiếp nhận (manual entry, transferring out).
class StaffVivaButton extends StatelessWidget {
  const StaffVivaButton({super.key});

  @override
  Widget build(BuildContext context) {
    final target = CrmTarget.page('/tiep-nhan', label: 'Tiếp nhận');
    if (target == null) return const SizedBox.shrink();
    return TextButton(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      onPressed: () => Navigator.pushNamed(
        context,
        target.routeName,
        arguments: 'Tiếp nhận',
      ),
      child: const Text('Mở trên Viva: nhập tay, chuyển phiếu cho người khác'),
    );
  }
}
