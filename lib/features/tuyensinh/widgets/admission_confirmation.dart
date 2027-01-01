import 'package:flutter/material.dart';
import '../../../data/admissions_test_repository.dart';

Future<String?> confirmAdmissionStep(
  BuildContext context,
  AdmissionsRow row,
  List<AdmissionsRow> advisers,
) async {
  final lead = row['cloudgo_lead_id'] ?? row['external_id'];
  final claimed = row['cloudgo_lead_id'] != null;
  final admitted = row['admitted_at'] != null;
  final choices = admitted
      ? {for (final a in advisers) '${a['id']}': '${a['full_name']}'}
      : {
          for (final he in ['A', 'B', 'C', 'D', 'E'])
            he: 'Hệ $he · TEST_TS27_$he',
        };
  String? selected;
  final confirm = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, change) => AlertDialog(
        scrollable: true,
        title: Text('Lead #$lead'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              !claimed
                  ? 'Chỉ nhận nếu đây đúng là lead TEST bạn vừa tạo trên CloudGO.'
                  : admitted
                  ? 'Chỉ ghi công một lần. Không phát sinh khoản chi.'
                  : 'Chọn hệ để nhập học vào lớp TEST.',
            ),
            if (claimed) const SizedBox(height: 16),
            if (claimed && choices.isEmpty)
              const Text('Chưa có tư vấn viên được cấp quyền.')
            else if (claimed)
              DropdownButtonFormField<String>(
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: admitted ? 'Tư vấn viên' : 'Hệ và lớp thử',
                ),
                items: [
                  for (final entry in choices.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => change(() => selected = value),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: claimed && selected == null
                ? null
                : () => Navigator.pop(ctx, true),
            child: Text(
              !claimed
                  ? 'Nhận lead'
                  : admitted
                  ? 'Ghi công'
                  : 'Nhập học',
            ),
          ),
        ],
      ),
    ),
  );
  return confirm == true ? (claimed ? selected : 'claim') : null;
}
