import 'package:flutter/material.dart';

import '../../components/time_wheel_sheet.dart';
import '../../theme/vd_tokens.dart';
import 'piece_cancel_dialog.dart';
import 'piece_people.dart';

const _richMark = '<!--task-';

/// Sửa: title, description (plain text only) and deadline of one piece, as
/// the web's edit form does (`PATCH /v1/tasks/:id`), then its people and Huỷ
/// việc. Pops the map of fields that CHANGED (`title`, `description`,
/// `due_at`), true when the piece was cancelled, or null on Đóng.
/// A formatted description (`<!--task-rich-v1-->` and friends) is never
/// offered for editing: the phone would flatten it.
class PieceEditSheet extends StatefulWidget {
  final String taskId;
  final String title;
  final String? description;
  final String? dueAt;

  /// The assignments as last loaded; null hides "Người thực hiện".
  final List<Map<String, dynamic>>? Function() people;
  final bool Function() canCancel;

  /// Sends an add or remove, reloads, and answers the refusal or null.
  final Future<String?> Function(String done, Future<void> Function() action)
  changePeople;
  final Future<void> Function() reload;

  const PieceEditSheet({
    super.key,
    required this.taskId,
    required this.title,
    required this.description,
    required this.dueAt,
    required this.people,
    required this.canCancel,
    required this.changePeople,
    required this.reload,
  });

  static Future<Object?> show(
    BuildContext context, {
    required String taskId,
    required String title,
    required String? description,
    required String? dueAt,
    required List<Map<String, dynamic>>? Function() people,
    required bool Function() canCancel,
    required Future<String?> Function(String, Future<void> Function())
    changePeople,
    required Future<void> Function() reload,
  }) => showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // A drag would close it even while a request runs.
    enableDrag: false,
    builder: (_) => PieceEditSheet(
      taskId: taskId,
      title: title,
      description: description,
      dueAt: dueAt,
      people: people,
      canCancel: canCancel,
      changePeople: changePeople,
      reload: reload,
    ),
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
  bool _busy = false;
  String? _peopleError;

  Future<void> _runPeople(String done, Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _peopleError = null;
    });
    final error = await widget.changePeople(done, action);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _peopleError = error;
    });
  }

  Future<void> _cancel() async {
    final done = await PieceCancelDialog.show(context, widget.taskId);
    if (done == null || !mounted) return;
    if (done) {
      Navigator.pop(context, true);
      return;
    }
    // Refused: someone may have handed in meanwhile.
    await widget.reload();
    if (mounted) setState(() {});
  }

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
    final time = await pickTimeOfDay(
      context,
      initial: TimeOfDay(hour: base.hour, minute: base.minute),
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
    final ok = !_busy && _title.text.trim().isNotEmpty && changes.isNotEmpty;
    final people = widget.people();
    final canCancel = widget.canCancel();
    return PopScope(
      canPop: !_busy,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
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
              if (people != null) ...[
                const SizedBox(height: 16),
                PiecePeopleEditor(
                  taskId: widget.taskId,
                  assignments: people,
                  canCancel: canCancel,
                  enabled: !_busy,
                  run: _runPeople,
                ),
                if (_busy) const LinearProgressIndicator(),
                if (_peopleError != null)
                  Text(_peopleError!, style: TextStyle(color: vd.danger)),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    child: const Text('Đóng'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey('edit-save'),
                    onPressed: ok
                        ? () => Navigator.pop(context, changes)
                        : null,
                    child: const Text('Lưu'),
                  ),
                ],
              ),
              if (canCancel) ...[
                const Divider(height: 32),
                OutlinedButton.icon(
                  key: const ValueKey('piece-cancel'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: vd.danger,
                    side: BorderSide(color: vd.danger),
                  ),
                  onPressed: _busy ? null : _cancel,
                  icon: const Icon(Icons.block, size: 18),
                  label: const Text('Huỷ việc'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
