import 'package:flutter/material.dart';

import '../../../models/support_request.dart';
import '../../../theme/vd_tokens.dart';
import '../../student_support/support_list_view_model.dart';
import '../../student_support/widgets/support_section.dart';
import '../tiep_nhan_list_view_model.dart';
import '../tiep_nhan_staff_models.dart';
import '../tiep_nhan_staff_ui.dart';

/// Tab "Phiếu": three segments and the list under them.
class StaffTicketsTab extends StatelessWidget {
  final TiepNhanListViewModel vm;
  final void Function(StaffTicket ticket) onOpen;
  final SupportListViewModel support;
  final void Function(SupportRequest request) onOpenSupport;
  const StaffTicketsTab({
    super.key,
    required this.vm,
    required this.onOpen,
    required this.support,
    required this.onOpenSupport,
  });

  static const _names = ['Đang mở', 'Chuyển đến tôi', 'Đã đóng'];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([vm, support]),
      builder: (context, _) => Column(
        children: [
          if (!vm.noRight)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: _Segment(vm: vm, index: i, name: _names[i]),
                    ),
                ],
              ),
            ),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (vm.noRight) {
      return const StaffMessage(
        'Bạn chưa được cấp quyền Tiếp nhận.',
        icon: Icons.lock_outline,
      );
    }
    final rows = vm.tickets;
    if (rows == null) {
      return vm.error != null
          ? StaffMessage(vm.error!, onRetry: vm.refresh)
          : const Center(child: CircularProgressIndicator());
    }
    // Requests moved to Hỏi nhà trường stay in sight beside open tickets.
    final section = vm.filterIndex == 0 && support.hasContent
        ? SupportSection(vm: support, onOpen: onOpenSupport)
        : null;
    final extra = section == null ? 0 : 1;
    return RefreshIndicator(
      onRefresh: () => Future.wait([vm.refresh(), support.refresh()]),
      child: rows.isEmpty
          ? ListView(
              children: [
                if (section != null)
                  Padding(padding: const EdgeInsets.all(12), child: section),
                const SizedBox(height: 80),
                StaffMessage(
                  vm.filterIndex == 1
                      ? 'Chưa có phiếu nào chuyển đến bạn.'
                      : vm.filterIndex == 2
                      ? 'Chưa có phiếu đã đóng.'
                      : 'Chưa có phiếu đang mở.',
                  icon: Icons.inbox_outlined,
                ),
                const Center(child: StaffVivaButton()),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: extra + rows.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index < extra) return section!;
                final i = index - extra;
                return i == rows.length
                    ? const Center(child: StaffVivaButton())
                    : _Row(ticket: rows[i], onTap: () => onOpen(rows[i]));
              },
            ),
    );
  }
}

class _Segment extends StatelessWidget {
  final TiepNhanListViewModel vm;
  final int index;
  final String name;
  const _Segment({required this.vm, required this.index, required this.name});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final on = vm.filterIndex == index;
    final badge = index == 1 && vm.incomingCount > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: on ? vd.primary : vd.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => vm.select(index),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  badge ? '$name (${vm.incomingCount})' : name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: on ? vd.onPrimary : vd.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final StaffTicket ticket;
  final VoidCallback onTap;
  const _Row({required this.ticket, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Material(
      color: vd.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ticket.studentName,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: vd.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${ticket.categoryLabel} · ${staffTime(ticket.when)}',
                style: TextStyle(color: vd.inkMuted),
              ),
              if (ticket.v2?.chat?.last case final last?) ...[
                const SizedBox(height: 4),
                Text(
                  '${last.fromStudent ? 'SV' : 'Cán bộ'}: ${last.body}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: vd.ink),
                ),
              ],
              const SizedBox(height: 8),
              if (ticket.v2 == null)
                StaffTrustChip(ticket)
              else
                StaffPhaseChips(ticket),
            ],
          ),
        ),
      ),
    );
  }
}
