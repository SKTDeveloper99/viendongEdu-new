import 'package:flutter/material.dart';
import 'give_extras.dart';

import '../../services/crm_api_service.dart';
import '../../services/ems_upload.dart';
import '../../theme/vd_tokens.dart';
import '../work/due_time.dart';
import '../work/nickname_api.dart';
import '../work/nickname_screen.dart';
import '../work/work_switch.dart';
import 'give_rich.dart';

/// The rest of the web's "Giao nhiệm vụ" form that the phone adds with the
/// server's PHONE_WORK_V2 switch: Ưu tiên, Cần duyệt, tệp tối thiểu, and for
/// two or more people "Một việc chung" or "Mỗi người một việc riêng".
class GiveOptions {
  String priority = 'normal';
  bool review = true;
  int minFiles = 0;
  String mode = 'shared';

  bool get isDefault =>
      priority == 'normal' && review && minFiles == 0 && mode == 'shared';
}

/// The result of `POST /v1/tasks`: the piece to open and, for "Mỗi người một
/// việc riêng", the đợt (batch) every piece belongs to.
class GiveResult {
  final String taskId;
  final String? batchId;
  final int count;
  const GiveResult(this.taskId, this.batchId, this.count);
}

abstract final class GiveV2Api {
  static Future<GiveResult> give({
    required String title,
    String description = '',
    DateTime? due,
    required List<String> people,
    List<String> partners = const [],
    // A job's own [people] are empty when it goes to the form's [people].
    List<({String title, DateTime? due, List<String> people})> items = const [],
    GiveOptions? options, // null: the form as before Build 2
    GiveExtras? extras,
    required String requestId,
  }) async {
    final separate =
        items.isNotEmpty || (options?.mode == 'separate' && people.length > 1);
    final link = extras?.link.trim() ?? '';
    final preparedDescription = options == null
        ? description
        : richDescription(description);
    final descriptionWithLink =
        extras != null &&
            (link.startsWith('http://') || link.startsWith('https://'))
        ? '$preparedDescription<!--task-link:${Uri.encodeComponent(link)}-->'
        : preparedDescription;
    final r = await CrmApiService.sendMap(
      'POST',
      '/v1/tasks',
      body: {
        'title': title,
        if (items.isNotEmpty)
          'items': [
            for (final item in items)
              {
                'title': item.title,
                if (item.due != null) 'due_at': vnDueIso(item.due!),
                if (item.people.isNotEmpty) 'assignee_user_ids': item.people,
                // With items the server reads partners per job only; a
                // receiver of a job is not also its partner.
                if (partners.any(
                  (p) =>
                      !(item.people.isEmpty ? people : item.people).contains(p),
                ))
                  'partner_user_ids': [
                    for (final p in partners)
                      if (!(item.people.isEmpty ? people : item.people)
                          .contains(p))
                        p,
                  ],
              },
          ],
        if (descriptionWithLink.isNotEmpty) 'description': descriptionWithLink,
        if (extras != null && extras.tokens.isNotEmpty)
          'title_tokens': extras.tokens.toList(),
        if (extras?.private == true) 'visibility': 'private',
        if (extras?.private == true && extras!.viewers.isNotEmpty)
          'viewer_user_ids': extras.viewers.keys.toList(),
        if (items.isEmpty && due != null) 'due_at': vnDueIso(due),
        'assignee_user_ids': people,
        if (items.isEmpty && partners.isNotEmpty) 'partner_user_ids': partners,
        if (options != null) 'priority': options.priority,
        'requires_review': options?.review ?? true,
        if (options != null && options.minFiles > 0)
          'min_submission_files': options.minFiles,
        // With items the server applies it inside each job.
        if (options != null)
          'assignment_mode': items.isEmpty
              ? (separate ? 'separate' : 'shared')
              : options.mode,
        'client_request_id': requestId,
      },
    );
    final id = (r['task'] as Map?)?['id']?.toString();
    if (id == null) throw EmsException('Máy chủ không trả về việc vừa giao.');
    final ids = r['task_ids'];
    return GiveResult(
      id,
      separate ? r['batch_id']?.toString() : null,
      ids is List ? ids.length : 1,
    );
  }

  /// A giver's file for every piece of a đợt:
  /// `POST /v1/tasks/batches/:id/source-files`.
  static Future<Map<String, dynamic>> attachToBatch(
    String batchId,
    List<int> bytes, {
    required String filename,
  }) => EmsUpload.file(
    '/v1/tasks/batches/$batchId/source-files',
    bytes: bytes,
    filename: filename,
  );
}

/// Chips of the people I gave a biệt danh to: one tap adds that person as a
/// receiver. "Biệt danh" opens the list to add, change or remove them.
class NicknameQuickPick extends StatefulWidget {
  final Set<String> chosen;
  final bool enabled;
  final void Function(String id, String name) onPick;
  const NicknameQuickPick({
    super.key,
    required this.chosen,
    required this.onPick,
    this.enabled = true,
  });

  @override
  State<NicknameQuickPick> createState() => _NicknameQuickPickState();
}

class _NicknameQuickPickState extends State<NicknameQuickPick> {
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await NicknameApi.list();
      if (mounted) setState(() => _rows = r);
    } catch (_) {
      // Quick picks are a convenience: the form works without them.
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final r in _rows)
        ActionChip(
          key: ValueKey('nick-pick-${r['person_user_id']}'),
          label: Text('${r['nickname']}'),
          avatar: widget.chosen.contains('${r['person_user_id']}')
              ? const Icon(Icons.check, size: 16)
              : null,
          onPressed: widget.enabled
              ? () => widget.onPick(
                  '${r['person_user_id']}',
                  '${r['full_name'] ?? r['nickname']}',
                )
              : null,
        ),
      TextButton.icon(
        key: const ValueKey('give-nicknames'),
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NicknameScreen()),
          );
          _load();
        },
        icon: const Icon(Icons.badge_outlined, size: 18),
        label: const Text('Biệt danh'),
      ),
    ],
  );
}

/// One file chosen for the piece: sent (tick) or waiting (with a way off).
class GiveFileTile extends StatelessWidget {
  final String name;
  final bool sent;
  final bool busy;
  final VoidCallback onRemove;
  const GiveFileTile({
    super.key,
    required this.name,
    required this.sent,
    required this.busy,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        sent ? Icons.check_circle : Icons.attach_file,
        color: sent ? vd.success : vd.inkMuted,
      ),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: sent || busy
          ? null
          : IconButton(
              tooltip: 'Bỏ tệp này',
              icon: const Icon(Icons.close),
              onPressed: onRemove,
            ),
    );
  }
}

/// "Việc cần làm" and "Mô tả (không bắt buộc)".
class GiveTextFields extends StatelessWidget {
  final TextEditingController title;
  final TextEditingController desc;
  final bool enabled;
  final VoidCallback onChanged;
  const GiveTextFields({
    super.key,
    required this.title,
    required this.desc,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextField(
        controller: title,
        enabled: enabled,
        onChanged: (_) => onChanged(),
        decoration: const InputDecoration(
          labelText: 'Việc cần làm',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: desc,
        enabled: enabled,
        minLines: 2,
        maxLines: 5,
        decoration: const InputDecoration(
          labelText: 'Mô tả (không bắt buộc)',
          border: OutlineInputBorder(),
        ),
      ),
      if (WorkSwitch.v2.value)
        Row(
          children: [
            IconButton(
              key: const ValueKey('give-bold'),
              tooltip: 'In đậm',
              onPressed: enabled
                  ? () => desc.value = boldSelection(desc.value)
                  : null,
              icon: const Icon(Icons.format_bold),
            ),
            IconButton(
              key: const ValueKey('give-bullets'),
              tooltip: 'Gạch đầu dòng',
              onPressed: enabled
                  ? () => desc.value = bulletLines(desc.value)
                  : null,
              icon: const Icon(Icons.format_list_bulleted),
            ),
          ],
        ),
    ],
  );
}
