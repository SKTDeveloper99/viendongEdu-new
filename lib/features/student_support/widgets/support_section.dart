import 'package:flutter/material.dart';

import '../../../models/support_request.dart';
import '../../../theme/vd_tokens.dart';
import '../support_list_view_model.dart';

/// "Hỏi nhà trường" above the open tickets. Put it in a list only when
/// [SupportListViewModel.hasContent].
class SupportSection extends StatelessWidget {
  final SupportListViewModel vm;
  final void Function(SupportRequest request) onOpen;
  const SupportSection({super.key, required this.vm, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Hỏi nhà trường bạn đang phụ trách',
          style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
        ),
        if (vm.failed)
          TextButton(
            onPressed: vm.refresh,
            child: const Text('Chưa tải được. Thử lại'),
          ),
        for (final r in vm.requests)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: vd.surface,
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                onTap: () => onOpen(r),
                title: Text(
                  r.studentName,
                  style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
                ),
                subtitle: Text(
                  '${r.title}\n${r.stateLabel}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
          ),
      ],
    );
  }
}
