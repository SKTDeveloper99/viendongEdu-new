import 'package:flutter/material.dart';

import '../../../components/support_status_strip.dart';
import '../../../services/crm_questions_api.dart';
import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan/tiep_nhan_models.dart';
import 'ticket_row.dart';

/// Finished tickets fold away; one waiting for the student never does.
bool isFinishedTicket(TiepNhanTicket t) =>
    !t.needsConfirmation &&
    const ['done', 'moved', 'cancelled', 'admin_closed'].contains(t.v2?.phase);

/// The Hỏi nhà trường list. Without a v2 ticket it is the plain list of
/// questions; with one it is split in three groups.
List<Widget> questionList({
  required List<TiepNhanTicket> tickets,
  required List<QuestionThread> threads,
  required void Function(TiepNhanTicket) onTicket,
  required void Function(QuestionThread) onThread,
}) {
  Widget row(QuestionThread t) =>
      QuestionThreadCard(thread: t, onTap: () => onThread(t));
  if (tickets.isEmpty) return [for (final t in threads) row(t)];
  final requests = threads.where((t) => t.support != null).toList();
  final questions = threads.where((t) => t.support == null).toList();
  final finished = tickets.where(isFinishedTicket).toList();
  return [
    _Heading(Icons.handshake_outlined, 'Tiếp nhận', '${tickets.length} phiếu'),
    for (final t in tickets.where((t) => !isFinishedTicket(t)))
      TicketRow(ticket: t, onTap: () => onTicket(t)),
    if (finished.isNotEmpty) _Finished(finished, onTicket),
    if (requests.isNotEmpty) ...[
      _Heading(Icons.flag_outlined, 'Yêu cầu bạn đã gửi', '${requests.length}'),
      for (final t in requests) row(t),
    ],
    if (questions.isNotEmpty) ...[
      _Heading(
        Icons.chat_bubble_outline,
        'Câu hỏi cho giảng viên',
        '${questions.length}',
      ),
      for (final t in questions) row(t),
    ],
  ];
}

class _Heading extends StatelessWidget {
  final IconData icon;
  final String title;
  final String count;
  const _Heading(this.icon, this.title, this.count);

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: vd.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(fontWeight: FontWeight.w800, color: vd.ink),
            ),
          ),
          Text(count, style: TextStyle(fontSize: 13, color: vd.inkMuted)),
        ],
      ),
    );
  }
}

class _Finished extends StatefulWidget {
  final List<TiepNhanTicket> tickets;
  final void Function(TiepNhanTicket) onTicket;
  const _Finished(this.tickets, this.onTicket);

  @override
  State<_Finished> createState() => _FinishedState();
}

class _FinishedState extends State<_Finished> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Card(
        color: context.vd.surfaceAlt,
        child: ListTile(
          title: Text('${widget.tickets.length} phiếu đã xong'),
          trailing: Icon(_open ? Icons.expand_less : Icons.expand_more),
          onTap: () => setState(() => _open = !_open),
        ),
      ),
      if (_open)
        for (final t in widget.tickets)
          TicketRow(ticket: t, onTap: () => widget.onTicket(t)),
    ],
  );
}

class QuestionThreadCard extends StatelessWidget {
  final QuestionThread thread;
  final VoidCallback onTap;
  const QuestionThreadCard({
    super.key,
    required this.thread,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(
        thread.subject,
        maxLines: 2,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            thread.preview.isEmpty
                ? (thread.isClosed ? 'Đã đóng' : 'Đang chờ phản hồi')
                : thread.preview,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (thread.support case final support?) ...[
            const SizedBox(height: 6),
            SupportStatusStrip(info: support, compact: true),
          ],
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

/// Under the new-question form when "Khác" is chosen.
class SupportRequestNote extends StatelessWidget {
  const SupportRequestNote({super.key});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.vd.infoSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      'Yêu cầu có người phụ trách và hạn trả lời. Bạn là người xác nhận khi '
      'việc đã xong.',
      style: TextStyle(color: context.vd.info),
    ),
  );
}
