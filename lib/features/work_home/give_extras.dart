import 'package:flutter/material.dart';

import '../../services/app_session.dart';
import '../../services/crm_api_service.dart';
import '../../utils/snack.dart';
import '../nhom/small_group_screens.dart' show PeoplePicker;
import '../work/work_switch.dart';

class GiveExtras {
  final Set<String> tokens = {};
  bool private = false;
  Map<String, String> viewers = {};
  String link = '';
  bool get isDefault =>
      tokens.isEmpty && !private && viewers.isEmpty && link.trim().isEmpty;
}

class GiveExtrasField extends StatefulWidget {
  final GiveExtras extras;
  final Map<String, String> receivers;
  final bool enabled;
  final void Function(Map<String, String>) onPeople;
  final VoidCallback onChanged;
  const GiveExtrasField({
    super.key,
    required this.extras,
    required this.receivers,
    required this.enabled,
    required this.onPeople,
    required this.onChanged,
  });

  @override
  State<GiveExtrasField> createState() => _GiveExtrasFieldState();
}

class _GiveExtrasFieldState extends State<GiveExtrasField> {
  Future<Map<String, dynamic>>? _directory;
  static const _tokens = {
    'person': 'Người thực hiện',
    'group': 'Nhóm / phòng ban',
    'recipient_count': 'Số người nhận',
    'assign_date': 'Ngày giao',
    'due_date': 'Hạn hoàn thành',
  };

  Future<void> _groups() async {
    try {
      final directory = await (_directory ??= CrmApiService.sendMap(
        'GET',
        '/v1/directory/assignable',
      ));
      if (!mounted) return;
      final people = {
        for (final p in (directory['people'] as List? ?? const []))
          '${(p as Map)['user_id']}': '${p['name'] ?? ''}',
      };
      final groups = (directory['groups'] as List? ?? const []).cast<Map>();
      final picked = <String>{};
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheet) => StatefulBuilder(
          builder: (context, update) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final group in groups)
                        CheckboxListTile(
                          key: ValueKey('give-group-${group['key']}'),
                          title: Text('${group['label']}'),
                          subtitle: Text(
                            '${(group['member_ids'] as List? ?? const []).length} người',
                          ),
                          value: picked.contains('${group['key']}'),
                          onChanged: (v) => update(() {
                            if (v == true) {
                              picked.add('${group['key']}');
                            } else {
                              picked.remove('${group['key']}');
                            }
                          }),
                        ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(sheet),
                  child: const Text('Thêm'),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      );
      final ids = <String>{
        for (final group in groups)
          if (picked.contains('${group['key']}'))
            ...((group['member_ids'] as List? ?? const []).map((e) => '$e')),
      }..remove(AppSession.instance.userId);
      widget.onPeople({
        for (final id in ids)
          if (people.containsKey(id)) id: people[id]!,
      });
    } on EmsException catch (e) {
      if (mounted) showErrorSnack(context, e.message);
    }
  }

  Future<void> _viewers() async {
    final selected = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => PeoplePicker(
          title: 'Người được xem thêm',
          exclude: widget.receivers.keys.toSet(),
        ),
      ),
    );
    if (selected != null) {
      widget.extras.viewers = {...widget.extras.viewers, ...selected};
      widget.onChanged();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      OutlinedButton.icon(
        key: const ValueKey('give-groups'),
        onPressed: widget.enabled ? _groups : null,
        icon: const Icon(Icons.groups_outlined),
        label: const Text('Chọn theo khoa / nhóm'),
      ),
      if (WorkSwitch.canPrivate.value) ...[
        SwitchListTile(
          key: const ValueKey('give-private'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Việc riêng tư'),
          value: widget.extras.private,
          onChanged: widget.enabled
              ? (v) {
                  widget.extras.private = v;
                  if (!v) widget.extras.viewers.clear();
                  widget.onChanged();
                }
              : null,
        ),
        if (widget.extras.private) ...[
          OutlinedButton(
            key: const ValueKey('give-viewers'),
            onPressed: widget.enabled ? _viewers : null,
            child: const Text('Người được xem thêm'),
          ),
          Wrap(
            children: [
              for (final e in widget.extras.viewers.entries)
                Chip(
                  label: Text(e.value),
                  onDeleted: widget.enabled
                      ? () {
                          widget.extras.viewers.remove(e.key);
                          widget.onChanged();
                        }
                      : null,
                ),
            ],
          ),
        ],
      ],
      Wrap(
        spacing: 4,
        children: [
          for (final e in _tokens.entries)
            FilterChip(
              key: ValueKey('give-token-${e.key}'),
              label: Text(e.value),
              selected: widget.extras.tokens.contains(e.key),
              onSelected: widget.enabled
                  ? (v) {
                      if (v) {
                        widget.extras.tokens.add(e.key);
                      } else {
                        widget.extras.tokens.remove(e.key);
                      }
                      widget.onChanged();
                    }
                  : null,
            ),
        ],
      ),
      TextField(
        key: const ValueKey('give-link'),
        enabled: widget.enabled,
        decoration: const InputDecoration(
          labelText: 'Liên kết (không bắt buộc)',
          border: OutlineInputBorder(),
        ),
        onChanged: (v) {
          widget.extras.link = v;
          widget.onChanged();
        },
      ),
    ],
  );
}
