import 'package:flutter/material.dart';

import '../../components/open_item.dart';
import '../../data/tiep_nhan_repository.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_confirm_block.dart';
import 'tiep_nhan_models.dart';
import 'tiep_nhan_rating_form.dart';
import 'tiep_nhan_ui.dart';

/// One ticket: content, closing result, and the student's own actions
/// (confirm a manual ticket, rate a closed one). Pops `true` after a change.
class TiepNhanDetailScreen extends StatefulWidget {
  final TiepNhanTicket ticket;
  final TiepNhanRepository repo;
  const TiepNhanDetailScreen({
    super.key,
    required this.ticket,
    this.repo = const TiepNhanRepository(),
  });

  @override
  State<TiepNhanDetailScreen> createState() => _TiepNhanDetailScreenState();
}

class _TiepNhanDetailScreenState extends State<TiepNhanDetailScreen> {
  late TiepNhanTicket _ticket = widget.ticket;

  Future<void> _refresh() async {
    try {
      final all = await widget.repo.list();
      final t = all.where((t) => t.id == _ticket.id).firstOrNull;
      if (mounted && t != null) setState(() => _ticket = t);
    } catch (_) {
      // Keep what is on screen.
    }
  }

  @override
  Widget build(BuildContext context) =>
      OpenItem(kind: OpenKind.studentTicket, id: _ticket.id, onRefresh: _refresh, child: _page());

  Widget _page() {
    final t = _ticket;
    final vd = context.vd;
    return Scaffold(
      backgroundColor: vd.bg,
      appBar: AppBar(title: Text(t.ticketNo.isEmpty ? 'Phiếu' : t.ticketNo)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tiepNhanTitle(t),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: vd.ink,
                  ),
                ),
              ),
              TiepNhanStatusChip(t),
            ],
          ),
          TiepNhanTransferLine(t),
          const SizedBox(height: 12),
          _line(context, 'Người tiếp', t.staffName),
          if (t.desk != null) _line(context, 'Bàn / phòng', t.desk!),
          _line(context, 'Thời gian', tiepNhanTime(t.when)),
          if (t.content != null) ...[
            const SizedBox(height: 12),
            _block(context, 'Nội dung', t.content!),
          ],
          if (t.isClosed) ...[
            const SizedBox(height: 12),
            _block(
              context,
              'Kết quả: ${tiepNhanCloseResult(t.closeResult)}',
              t.closeNote ?? '',
            ),
          ],
          if (t.needsConfirmation)
            TiepNhanConfirmBlock(
              ticket: t,
              repo: widget.repo,
              onDone: () => Navigator.pop(context, true),
            ),
          if (t.canRate) ...[
            const SizedBox(height: 20),
            TiepNhanRatingForm(
              ticket: t,
              repo: widget.repo,
              onDone: () => Navigator.pop(context, true),
            ),
          ],
        ],
      ),
    );
  }

  Widget _line(BuildContext context, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: TextStyle(color: context.vd.inkMuted),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: context.vd.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _block(BuildContext context, String title, String body) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.vd.surfaceAlt,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: context.vd.hairline),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontWeight: FontWeight.w700, color: context.vd.ink),
        ),
        if (body.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(body, style: TextStyle(color: context.vd.ink)),
        ],
      ],
    ),
  );
}
