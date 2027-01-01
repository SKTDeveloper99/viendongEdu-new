import 'package:flutter/material.dart';

import '../../../data/tiep_nhan_repository.dart';
import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan/tiep_nhan_models.dart';
import '../../tiep_nhan/tiep_nhan_rating_form.dart';
import '../../tiep_nhan/tiep_nhan_ui.dart';
import '../chat_models.dart';
import 'draft_form.dart';

/// What the staff reported, then the student's answer: "Đã xong" (stars),
/// "Chưa xong" (a reason) or, within 7 days of done, "Mở lại phiếu".
class VerdictPanel extends StatefulWidget {
  final TiepNhanTicket ticket;
  final TiepNhanRepository repo;
  final Future<void> Function(String reason) onNotDone;
  final VoidCallback onDone;
  const VerdictPanel({
    super.key,
    required this.ticket,
    required this.repo,
    required this.onNotDone,
    required this.onDone,
  });

  @override
  State<VerdictPanel> createState() => _VerdictPanelState();
}

class _VerdictPanelState extends State<VerdictPanel> {
  /// true = "Đã xong", false = "Chưa xong" or reopening; null = not chosen.
  bool? _answer;

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    final v2 = t.v2!;
    final vd = context.vd;
    // Closed by the school: nothing was reported, it can only be reopened.
    if (v2.phase == 'admin_closed') {
      return v2.canReopen ? _reopen(context) : const SizedBox.shrink();
    }
    final reported = v2.isWaiting || v2.phase == 'done';
    if (!reported) return const SizedBox.shrink();
    final at = t.closedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(context, [
          Text(
            at == null
                ? '${t.staffName} đã báo'
                : '${t.staffName} báo ngày ${_day(at)}',
            style: TextStyle(color: vd.inkMuted),
          ),
          Text(
            tiepNhanCloseResult(t.closeResult),
            style: TextStyle(fontWeight: FontWeight.w800, color: vd.ink),
          ),
          if (t.closeNote != null)
            Text(t.closeNote!, style: TextStyle(color: vd.ink)),
        ]),
        if (v2.isWaiting) _ask(context) else if (v2.canReopen) _reopen(context),
      ],
    );
  }

  Widget _ask(BuildContext context) {
    final t = widget.ticket;
    return _card(context, [
      Text(
        'Việc của bạn đã xong chưa?',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: context.vd.ink,
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(child: _choice('Đã xong', true)),
          const SizedBox(width: 10),
          Expanded(child: _choice('Chưa xong', false)),
        ],
      ),
      const SizedBox(height: 8),
      if (_answer == true)
        TiepNhanRatingForm(
          ticket: t,
          repo: widget.repo,
          presetDone: true,
          draftKey: 'tn_rate_${t.id}',
          onDone: widget.onDone,
        )
      else if (_answer == false)
        _reason()
      else
        Text(
          'Phiếu chỉ đóng khi bạn bấm Đã xong. Chưa xong hoặc nhắn thêm thì '
          '${t.staffName} phải làm tiếp.',
          style: TextStyle(fontSize: 13, color: context.vd.inkMuted),
        ),
    ]);
  }

  Widget _reopen(BuildContext context) => _answer == false
      ? _card(context, [_reason()])
      : OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => setState(() => _answer = false),
          child: const Text('Mở lại phiếu'),
        );

  Widget _reason() => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: DraftForm(
      draftKey: 'tn_notdone_${widget.ticket.id}',
      label: 'Việc nào chưa xong?',
      // A hand-entered ticket has no chat: staff cannot read the reason there.
      helper: widget.ticket.v2?.chat == null
          ? 'Nhà trường sẽ xem phần này.'
          : '${widget.ticket.staffName} sẽ đọc được phần này.',
      button: 'Gửi',
      maxChars: chatMaxChars,
      onSubmit: (text) async {
        await widget.onNotDone(text);
        if (mounted) setState(() => _answer = null);
      },
    ),
  );

  Widget _choice(String label, bool value) {
    void pick() => setState(() => _answer = value);
    final style = ButtonStyle(
      minimumSize: WidgetStateProperty.all(const Size(0, 48)),
    );
    return _answer == value || (_answer == null && value)
        ? FilledButton(style: style, onPressed: pick, child: Text(label))
        : OutlinedButton(style: style, onPressed: pick, child: Text(label));
  }

  static String _day(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}';

  Widget _card(BuildContext context, List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.vd.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.vd.hairline),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}
