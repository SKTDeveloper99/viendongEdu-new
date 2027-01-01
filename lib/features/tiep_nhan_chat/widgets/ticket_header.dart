import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan/tiep_nhan_models.dart';
import '../../tiep_nhan/tiep_nhan_ui.dart';

/// Ticket number, type, chip and where and when the two met.
class TicketHeader extends StatelessWidget {
  final TiepNhanTicket ticket;
  const TicketHeader(this.ticket, {super.key});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final when = ticket.when;
    final meeting = [
      ?ticket.desk,
      if (when != null) '${tiepNhanTime(when)}/${when.year}',
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: vd.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: vd.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                [
                  ticket.ticketNo,
                  if (ticket.category != null) tiepNhanTitle(ticket),
                ].where((s) => s.isNotEmpty).join(' · '),
                style: TextStyle(fontWeight: FontWeight.w800, color: vd.ink),
              ),
              TiepNhanStatusChip(ticket),
            ],
          ),
          if (meeting.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(meeting, style: TextStyle(color: vd.inkMuted)),
          ],
          TiepNhanTransferLine(ticket),
        ],
      ),
    );
  }
}

/// Shown to the student before the first message.
class TicketFirstPrompt extends StatefulWidget {
  final bool askCategory;
  final Future<void> Function(String category) onCategory;
  const TicketFirstPrompt({
    super.key,
    required this.askCategory,
    required this.onCategory,
  });

  @override
  State<TicketFirstPrompt> createState() => _TicketFirstPromptState();
}

class _TicketFirstPromptState extends State<TicketFirstPrompt> {
  bool _busy = false;

  Future<void> _pick(String category) async {
    setState(() => _busy = true);
    try {
      await widget.onCategory(category);
    } catch (e) {
      if (mounted) tiepNhanSnack(context, tiepNhanErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Bạn cần hỗ trợ việc gì?',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: vd.ink,
            ),
          ),
          if (widget.askCategory) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final e in tiepNhanCategories.entries)
                  ActionChip(
                    label: Text(e.value),
                    onPressed: _busy ? null : () => _pick(e.key),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Mỗi phiếu chỉ cho một việc. Việc dài hơn hãy chuyển sang Hỏi nhà '
            'trường.',
            style: TextStyle(color: vd.inkMuted),
          ),
        ],
      ),
    );
  }
}
