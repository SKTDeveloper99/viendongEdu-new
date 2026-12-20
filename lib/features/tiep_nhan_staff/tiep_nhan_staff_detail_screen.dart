import 'package:flutter/material.dart';

import '../../data/tiep_nhan_staff_repository.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_detail_view_model.dart';
import 'tiep_nhan_staff_models.dart';
import 'tiep_nhan_staff_ui.dart';
import 'widgets/close_section.dart';
import 'widgets/edit_section.dart';
import 'widgets/transfer_bar.dart';

/// One ticket. Pops with `true` when something changed.
class TiepNhanStaffDetailScreen extends StatefulWidget {
  final String ticketId;
  final TiepNhanStaffRepository repo;
  const TiepNhanStaffDetailScreen({
    super.key,
    required this.ticketId,
    this.repo = const TiepNhanStaffRepository(),
  });

  @override
  State<TiepNhanStaffDetailScreen> createState() => _DetailState();
}

class _DetailState extends State<TiepNhanStaffDetailScreen> {
  late final _vm = TiepNhanDetailViewModel(widget.repo, widget.ticketId);

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> action, [String? ok]) async {
    final err = await action;
    if (!mounted) return;
    staffSnack(context, err ?? ok ?? 'Đã lưu.');
  }

  Future<void> _giveBack() async {
    final c = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Trả lại phiếu'),
          content: TextField(
            controller: c,
            minLines: 2,
            maxLines: 4,
            autofocus: true,
            onChanged: (_) => set(() {}),
            decoration: InputDecoration(
              labelText: 'Lý do (ít nhất 10 ký tự)',
              counterText: '${c.text.trim().length}/10',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: c.text.trim().length >= 10
                  ? () => Navigator.pop(ctx, c.text)
                  : null,
              child: const Text('Trả lại'),
            ),
          ],
        ),
      ),
    );
    c.dispose();
    if (reason != null) await _run(_vm.giveBack(reason), 'Đã trả lại phiếu.');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _vm.changed);
      },
      child: Scaffold(
        backgroundColor: context.vd.bg,
        appBar: AppBar(title: const Text('Phiếu tiếp nhận')),
        body: ListenableBuilder(listenable: _vm, builder: (_, _) => _body()),
      ),
    );
  }

  Widget _body() {
    final d = _vm.detail;
    if (d == null) {
      return _vm.error != null
          ? StaffMessage(_vm.error!, onRetry: _vm.load)
          : const Center(child: CircularProgressIndicator());
    }
    final t = d.ticket;
    final vd = context.vd;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          t.studentName,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: vd.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${t.mssv} · ${t.classCode}\n${t.ticketNo} · ${staffTime(t.when)}',
          style: TextStyle(color: vd.inkMuted),
        ),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: StaffTrustChip(t)),
        const SizedBox(height: 16),
        StaffTransferBar(
          ticket: t,
          busy: _vm.busy,
          onAccept: () => _run(_vm.accept(), 'Đã nhận phiếu.'),
          onReturn: _giveBack,
        ),
        if (t.canClose) ...[
          StaffEditSection(
            ticket: t,
            busy: _vm.busy,
            onSave: (cat, text) => _run(_vm.save(category: cat, content: text)),
          ),
          const SizedBox(height: 20),
          StaffCloseSection(
            busy: _vm.busy,
            onClose: (r, n) => _run(_vm.close(r, n), 'Đã đóng phiếu.'),
          ),
        ] else
          _readOnly(t),
        if (d.events.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            'Lịch sử',
            style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
          ),
          for (final e in d.events)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${staffTime(e.at)} · ${e.label}'
                '${e.actor.isEmpty ? '' : ' · ${e.actor}'}',
                style: TextStyle(color: vd.inkMuted),
              ),
            ),
        ],
        const SizedBox(height: 16),
        const Center(child: StaffVivaButton()),
      ],
    );
  }

  Widget _readOnly(StaffTicket t) {
    final vd = context.vd;
    final lines = [
      t.categoryLabel,
      if (t.content != null) t.content!,
      if (t.closeResult != null)
        'Kết quả: ${staffCloseResults[t.closeResult] ?? t.closeResult}',
      if (t.closeNote != null) t.closeNote!,
    ];
    return Text(
      lines.join('\n'),
      style: TextStyle(fontSize: 16, color: vd.ink),
    );
  }
}
