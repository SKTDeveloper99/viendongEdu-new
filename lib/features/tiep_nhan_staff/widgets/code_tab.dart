import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../tiep_nhan_code_view_model.dart';
import '../tiep_nhan_staff_models.dart';
import '../tiep_nhan_staff_ui.dart';
import 'code_card.dart';
import 'scanned_card.dart';
import 'student_code_field.dart';

/// Tab "Mã của tôi".
class StaffCodeTab extends StatelessWidget {
  final TiepNhanCodeViewModel vm;
  final void Function(StaffTicket ticket) onOpenTicket;
  const StaffCodeTab({super.key, required this.vm, required this.onOpenTicket});

  Future<void> _notThis(BuildContext context) async {
    final err = await vm.notThisStudent();
    if (err != null && context.mounted) staffSnack(context, err);
  }

  Future<void> _typed(String digits) async {
    final t = await vm.useStudentCode(digits);
    if (t != null) onOpenTicket(t);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        if (vm.noRight) {
          return const StaffMessage(
            'Bạn chưa được cấp quyền Tiếp nhận.',
            icon: Icons.lock_outline,
          );
        }
        final c = vm.code;
        final scanned = vm.scanned;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (scanned != null) ...[
              StaffScannedCard(
                ticket: scanned,
                onYes: () {
                  vm.dismissScanned();
                  onOpenTicket(scanned);
                },
                onNo: () => _notThis(context),
              ),
              const SizedBox(height: 20),
            ],
            Text(
              'Đưa mã QR cho sinh viên quét, hoặc đọc 6 số này.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.vd.inkMuted),
            ),
            const SizedBox(height: 16),
            if (c != null)
              StaffCodeCard(vm: vm, code: c)
            else if (vm.error != null)
              StaffMessage(vm.error!, onRetry: vm.renew)
            else
              const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              ),
            const SizedBox(height: 28),
            StaffStudentCodeField(
              busy: vm.typing,
              error: vm.typedError,
              onSubmit: _typed,
            ),
          ],
        );
      },
    );
  }
}
