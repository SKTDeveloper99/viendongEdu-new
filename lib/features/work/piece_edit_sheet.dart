import 'package:flutter/material.dart';

import '../../theme/vd_tokens.dart';

const _richMark = '<!--task-';

/// Sửa: title, description (plain text only) and deadline of one piece, as
/// the web's edit form does (`PATCH /v1/tasks/:id`). Pops the map of fields
/// that CHANGED (`title`, `description`, `due_at`), or null when cancelled.
/// A formatted description (`<!--task-rich-v1-->` and friends) is never
/// offered for editing: the phone would flatten it.
class PieceEditSheet extends StatefulWidget {
  final String title;
  final String? description;
  final String? dueAt;

  const PieceEditSheet({
    super.key,
    required this.title,
    required this.description,
    required this.dueAt,
  });

  static Future<Map<String, dynamic>?> show(
    BuildContext context, {
    required String title,
    required String? description,
    required String? dueAt,
  }) => showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        PieceEditSheet(title: title, description: description, dueAt: dueAt),
  );

  @override
  State<PieceEditSheet> createState() => _PieceEditSheetState();
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Vietnam wall time as the web's `YYYY-MM-DDTHH:mm`, whatever the phone's
/// zone; '' when there is no deadline.
String _vnMinute(DateTime? d) => d == null
    ? ''
    : '${d.year}-${_two(d.month)}-${_two(d.day)}T${_two(d.hour)}:${_two(d.minute)}';

DateTime? _vnWall(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return null;
  return d.toUtc().add(const Duration(hours: 7));
}

class _PieceEditSheetState extends State<PieceEditSheet> {
  late final _title = TextEditingController(text: widget.title);
  late final _desc = TextEditingController(text: widget.description ?? '');
  late final DateTime? _origDue = _vnWall(widget.dueAt);
  late DateTime? _due = _origDue;
  late final bool _plain = !(widget.description ?? '').contains(_richMark);

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Map<String, dynamic> _changes() => {
    if (_title.text.trim() != widget.title.trim()) 'title': _title.text.trim(),
    if (_plain && _desc.text != (widget.description ?? ''))
      'description': _desc.text.trim().isEmpty ? null : _desc.text,
    if (_vnMinute(_due) != _vnMinute(_origDue))
      'due_at': _due == null ? null : '${_vnMinute(_due)}:00+07:00',
  };

  Future<void> _pick() async {
    final base = _due ?? DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
    );
    if (time == null) return;
    setState(
      () =>
          _due = DateTime(day.year, day.month, day.day, time.hour, time.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final changes = _changes();
    final ok = _title.text.trim().isNotEmpty && changes.isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const ValueKey('edit-title'),
              controller: _title,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Tiêu đề',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (_plain)
              TextField(
                key: const ValueKey('edit-desc'),
                controller: _desc,
                onChanged: (_) => setState(() {}),
                minLines: 2,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Mô tả',
                  border: OutlineInputBorder(),
                ),
              )
            else
              Text(
                'Mô tả có định dạng: sửa trên Viva web',
                key: const ValueKey('edit-rich-note'),
                style: TextStyle(color: vd.inkMuted),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('edit-due'),
                    onPressed: _pick,
                    icon: const Icon(Icons.event, size: 18),
                    label: Text(
                      _due == null
                          ? 'Chưa đặt hạn'
                          : 'Hạn ${_two(_due!.hour)}:${_two(_due!.minute)} '
                                '${_two(_due!.day)}/${_two(_due!.month)}/'
                                '${_due!.year}',
                    ),
                  ),
                ),
                if (_due != null)
                  TextButton(
                    key: const ValueKey('edit-clear-due'),
                    onPressed: () => setState(() => _due = null),
                    child: const Text('Xóa hạn'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Hủy'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('edit-save'),
                  onPressed: ok ? () => Navigator.pop(context, changes) : null,
                  child: const Text('Lưu'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
