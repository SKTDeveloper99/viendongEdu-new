import 'package:flutter/material.dart';

import '../../data/tiep_nhan_staff_repository.dart';
import '../../services/offline_snapshot.dart';
import '../../theme/vd_tokens.dart';
import '../tiep_nhan_chat/widgets/blocked_notice.dart';
import 'tiep_nhan_detail_view_model.dart';
import 'tiep_nhan_staff_models.dart';
import 'tiep_nhan_staff_ui.dart';
import 'widgets/admin_actions.dart';
import 'widgets/chat_detail.dart';
import 'widgets/close_section.dart';
import 'widgets/edit_section.dart';
import 'widgets/gone_view.dart';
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
      child: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final d = _vm.detail;
          if (_vm.gone) return StaffTicketGone(ticketId: widget.ticketId);
          if (d?.ticket.v2 != null) {
            return StaffChatDetail(vm: _vm, detail: d!, processing: _body());
          }
          return Scaffold(
            backgroundColor: context.vd.bg,
            appBar: AppBar(title: const Text('Phiếu tiếp nhận')),
            body: _body(),
          );
        },
      ),
    );
  }

  /// Chat v2: reports the work as done and drops the note draft.
  Future<void> _report(StaffTicket t, String result, String note) async {
    final error = await _vm.close(result, note);
    if (error == null) {
      await OfflineSnapshot.saveDraft('tn_close_${t.id}', <String, dynamic>{});
    }
    if (!mounted) return;
    staffSnack(context, error ?? 'Đã báo xong, chờ SV xác nhận.');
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
    final v2 = t.v2;
    // An unknown phase is read-only; an admin reports on another's ticket.
    final own = t.canClose && (v2?.isKnown ?? true);
    final admin = v2?.adminActions ?? const <String>{};
    final canReport = own || admin.contains('report_done');
    final canEdit = own || admin.contains('edit');
    final children = <Widget>[
      // Chat v2 names the student in the app bar.
      if (v2 == null) ...[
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
      ] else
        StaffPhaseChips(t),
      const SizedBox(height: 16),
        StaffTransferBar(
          ticket: t,
          busy: _vm.busy,
          onAccept: () => _run(_vm.accept(), 'Đã nhận phiếu.'),
          onReturn: _giveBack,
        ),
        if (canEdit || canReport) ...[
          if (canEdit) ...[
            StaffEditSection(
              ticket: t,
              busy: _vm.busy,
              onSave: (c, text) => _run(_vm.save(category: c, content: text)),
            ),
            const SizedBox(height: 20),
          ],
          if (canReport) StaffCloseSection(
            busy: _vm.busy,
            draftKey: v2 == null ? null : 'tn_close_${t.id}',
            onClose: v2 == null
                ? (r, n) => _run(_vm.close(r, n), 'Đã đóng phiếu.')
                : (r, n) => _report(t, r, n),
          ),
          if (!canReport) _readOnly(t),
        ] else ...[
          _readOnly(t),
          if (v2?.isWaiting == true)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                staffKeepsTicketText,
                style: TextStyle(color: vd.inkMuted),
              ),
            ),
        ],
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
        if (v2 != null) StaffAdminActions(vm: _vm, v2: v2, ownerId: t.staffId),
        const SizedBox(height: 16),
        const Center(child: StaffVivaButton()),
    ];
    if (v2 == null) {
      return ListView(padding: const EdgeInsets.all(16), children: children);
    }
    // Not lazy: a half-typed field must not be thrown away by scrolling.
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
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
