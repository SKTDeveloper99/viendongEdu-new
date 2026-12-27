import 'package:flutter/material.dart';
import '../nhom/small_group_screens.dart';

import '../work/due_time.dart';
import '../../theme/vd_tokens.dart';
import 'give_item_people.dart';
import 'give_v2.dart' show GiveOptions;

class GivePeopleButton extends StatelessWidget {
  final Map<String, String> people;
  final Map<String, String> partners;
  final bool enabled;
  final ValueChanged<Map<String, String>> onSelected;
  const GivePeopleButton({
    super.key,
    required this.people,
    required this.partners,
    required this.enabled,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: enabled
        ? () async {
            final selected = await Navigator.push<Map<String, String>>(
              context,
              MaterialPageRoute(
                builder: (_) => PeoplePicker(
                  title: 'Giao cho ai?',
                  exclude: partners.keys.toSet(),
                ),
              ),
            );
            if (selected != null) onSelected(selected);
          }
        : null,
    icon: const Icon(Icons.person_add_alt),
    label: Text(
      people.isEmpty ? 'Chọn người nhận' : people.values.join(', '),
      overflow: TextOverflow.ellipsis,
    ),
  );
}

const _priorities = {
  'normal': 'Bình thường',
  'high': 'Cao',
  'urgent': 'Khẩn cấp',
  'low': 'Thấp',
};

class GiveOptionsField extends StatelessWidget {
  final GiveOptions options;
  final int peopleCount;
  final bool enabled;
  final VoidCallback onChanged;
  const GiveOptionsField({
    super.key,
    required this.options,
    required this.peopleCount,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          key: const ValueKey('give-priority'),
          initialValue: options.priority,
          decoration: const InputDecoration(
            labelText: 'Ưu tiên',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final e in _priorities.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: enabled
              ? (v) {
                  options.priority = v ?? 'normal';
                  onChanged();
                }
              : null,
        ),
        SwitchListTile(
          key: const ValueKey('give-review'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Cần duyệt trước khi hoàn thành'),
          value: options.review,
          onChanged: enabled
              ? (v) {
                  options.review = v;
                  onChanged();
                }
              : null,
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                'Tệp minh chứng tối thiểu',
                style: TextStyle(color: vd.ink),
              ),
            ),
            IconButton(
              key: const ValueKey('give-minfiles-less'),
              onPressed: enabled && options.minFiles > 0
                  ? () {
                      options.minFiles--;
                      onChanged();
                    }
                  : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text('${options.minFiles}', key: const ValueKey('give-minfiles')),
            IconButton(
              key: const ValueKey('give-minfiles-more'),
              onPressed: enabled && options.minFiles < 20
                  ? () {
                      options.minFiles++;
                      onChanged();
                    }
                  : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
        if (peopleCount > 1)
          SegmentedButton<String>(
            key: const ValueKey('give-mode'),
            segments: const [
              ButtonSegment(value: 'shared', label: Text('Một việc chung')),
              ButtonSegment(
                value: 'separate',
                label: Text('Mỗi người một việc'),
              ),
            ],
            selected: {options.mode},
            onSelectionChanged: enabled
                ? (s) {
                    options.mode = s.first;
                    onChanged();
                  }
                : null,
          ),
      ],
    );
  }
}

class GiveSingleDueField extends StatelessWidget {
  final DateTime? due;
  final bool enabled;
  final ValueChanged<DateTime> onChanged;
  const GiveSingleDueField({
    super.key,
    required this.due,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: enabled
        ? () async {
            final value = await pickDueDateTime(context, initial: due);
            if (value != null) onChanged(value);
          }
        : null,
    icon: const Icon(Icons.event),
    label: Text(
      due == null ? 'Chọn hạn (ngày và giờ)' : 'Hạn ${dueWallLabel(due!)}',
    ),
  );
}

class GiveItem {
  final TextEditingController title = TextEditingController();
  DateTime? due;

  /// This job's own people, user id to name; empty: the form's people.
  Map<String, String> people = {};
  bool get touched =>
      title.text.trim().isNotEmpty || due != null || people.isNotEmpty;
  void dispose() => title.dispose();
}

/// The jobs as [GiveV2Api.give] takes them.
List<({String title, DateTime? due, List<String> people})> giveItemRows(
  List<GiveItem> items,
) => [
  for (final item in items)
    (
      title: item.title.text.trim(),
      due: item.due,
      people: item.people.keys.toList(),
    ),
];

/// Two or more jobs, each with a name and at least one receiver.
bool giveItemsReady(List<GiveItem> items, Iterable<String> formPeople) =>
    items.length >= 2 &&
    items.every(
      (item) =>
          item.title.text.trim().isNotEmpty &&
          giveReceivers(item, formPeople).isNotEmpty,
    );

class GiveItemsField extends StatefulWidget {
  final List<GiveItem> items;
  final bool enabled;
  final VoidCallback onChanged;
  const GiveItemsField({
    super.key,
    required this.items,
    required this.enabled,
    required this.onChanged,
  });

  @override
  State<GiveItemsField> createState() => _GiveItemsFieldState();
}

class _GiveItemsFieldState extends State<GiveItemsField> {
  bool get _on => widget.items.isNotEmpty;

  void _toggle(bool value) {
    if (value) {
      widget.items.addAll([GiveItem(), GiveItem()]);
    } else {
      for (final item in widget.items) {
        item.dispose();
      }
      widget.items.clear();
    }
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SwitchListTile(
        key: const ValueKey('give-items-toggle'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Nhiều đầu việc'),
        value: _on,
        onChanged: widget.enabled ? _toggle : null,
      ),
      if (_on) ...[
        for (var i = 0; i < widget.items.length; i++) _row(context, i),
        if (widget.items.length < 20)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('give-item-add'),
              onPressed: widget.enabled
                  ? () {
                      widget.items.add(GiveItem());
                      widget.onChanged();
                    }
                  : null,
              icon: const Icon(Icons.add),
              label: const Text('Thêm đầu việc'),
            ),
          ),
      ],
    ],
  );

  Widget _row(BuildContext context, int i) {
    final item = widget.items[i];
    return Column(
      children: [
        TextField(
          key: ValueKey('give-item-title-$i'),
          controller: item.title,
          enabled: widget.enabled,
          onChanged: (_) => widget.onChanged(),
          decoration: InputDecoration(
            labelText: 'Đầu việc ${i + 1}',
            border: const OutlineInputBorder(),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: GiveItemPeople(
            index: i,
            item: item,
            enabled: widget.enabled,
            onChanged: widget.onChanged,
          ),
        ),
        Row(
          children: [
            Flexible(
              child: OutlinedButton.icon(
                key: ValueKey('give-item-due-$i'),
                onPressed: widget.enabled
                    ? () async {
                        final due = await pickDueDateTime(
                          context,
                          initial: item.due,
                        );
                        if (due != null) {
                          item.due = due;
                          widget.onChanged();
                        }
                      }
                    : null,
                icon: const Icon(Icons.event),
                label: Text(
                  item.due == null
                      ? 'Chọn hạn'
                      : 'Hạn ${dueWallLabel(item.due!)}',
                ),
              ),
            ),
            if (widget.items.length > 2)
              IconButton(
                key: ValueKey('give-item-remove-$i'),
                onPressed: widget.enabled
                    ? () {
                        widget.items.removeAt(i).dispose();
                        widget.onChanged();
                      }
                    : null,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// The form's one send button, and what it is about to do.
class GiveSendButton extends StatelessWidget {
  final bool busy;
  final bool created;
  final int files;
  final int unsent;
  final VoidCallback? onPressed;
  const GiveSendButton({
    super.key,
    required this.busy,
    required this.created,
    required this.files,
    required this.unsent,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => FilledButton(
    key: const ValueKey('give-send'),
    onPressed: onPressed,
    child: Text(
      busy
          ? 'Đang giao…'
          : created
          ? 'Gửi lại $unsent tệp chưa gửi'
          : files == 0
          ? 'Giao việc'
          : 'Giao việc kèm $files tệp',
    ),
  );
}
