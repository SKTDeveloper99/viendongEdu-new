import 'package:flutter/material.dart';

import '../../theme/vd_tokens.dart';
import '../nhom/small_group_screens.dart' show PeoplePicker;
import 'piece_giver_api.dart';
import 'work_api.dart' show statusLabel;

/// "Người thực hiện" inside Sửa: the giver adds or takes off people, as the
/// web's task window does (`POST /v1/tasks/:id/assignees {user_ids}`,
/// `DELETE /v1/tasks/:id/assignees/:id`). Applies at once; the server decides
/// who may and refuses a person who already handed in.
class PiecePeopleEditor extends StatelessWidget {
  final String taskId;
  final List<Map<String, dynamic>> assignments;

  /// Whether Huỷ việc sits below, to point at it for the last person.
  final bool canCancel;
  final bool enabled;
  final Future<void> Function(String done, Future<void> Function() action) run;
  const PiecePeopleEditor({
    super.key,
    required this.taskId,
    required this.assignments,
    required this.canCancel,
    required this.enabled,
    required this.run,
  });

  Future<void> _add(BuildContext context) async {
    final have = {
      for (final a in assignments)
        if (a['assignee_user_id'] != null) '${a['assignee_user_id']}',
    };
    final picked = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => PeoplePicker(title: 'Thêm người', exclude: have),
      ),
    );
    if (picked == null || picked.isEmpty) return;
    await run(
      'Đã thêm ${picked.length} người.',
      () => PieceGiverApi.addPeople(taskId, picked.keys.toList()),
    );
  }

  Future<void> _remove(BuildContext context, Map<String, dynamic> a) async {
    final name = '${a['teacher_name'] ?? 'người này'}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text('Bỏ $name khỏi việc?'),
        content: const Text('Người này sẽ không còn thấy việc này nữa.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            key: const ValueKey('piece-remove-ok'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Bỏ khỏi việc'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final id = '${a['assignee_user_id'] ?? a['teacher_id']}';
    await run(
      'Đã bỏ $name khỏi việc.',
      () => PieceGiverApi.removePerson(taskId, id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final live = [
      for (final a in assignments)
        if (a['status'] != 'cancelled') a,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Người thực hiện',
          style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
        ),
        for (final a in live)
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    '${a['teacher_name'] ?? '—'} · '
                    '${statusLabel('${a['status']}')}',
                    style: TextStyle(color: vd.ink),
                  ),
                ),
              ),
              if (live.length > 1 &&
                  !const {
                    'submitted',
                    'in_review',
                    'done',
                  }.contains(a['status']))
                IconButton(
                  key: ValueKey('piece-remove-${a['id']}'),
                  tooltip: 'Bỏ khỏi việc',
                  onPressed: enabled ? () => _remove(context, a) : null,
                  icon: const Icon(Icons.person_remove_outlined),
                ),
            ],
          ),
        if (live.length == 1)
          Text(
            canCancel
                ? 'Việc cần ít nhất một người. Muốn dừng việc, bấm Huỷ việc ở dưới.'
                : 'Việc cần ít nhất một người.',
            style: TextStyle(color: vd.inkMuted, fontSize: 12),
          ),
        TextButton.icon(
          key: const ValueKey('piece-add-people'),
          onPressed: enabled ? () => _add(context) : null,
          icon: const Icon(Icons.person_add_alt, size: 18),
          label: const Text('Thêm người'),
        ),
      ],
    );
  }
}
