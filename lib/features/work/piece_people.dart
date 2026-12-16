part of 'piece_screen.dart';

// Build 2 (server switch PHONE_WORK_V2): the giver adds or takes off people
// on a piece after giving it, as the web's task window does
// (`POST /v1/tasks/:id/assignees {user_ids}`,
// `DELETE /v1/tasks/:id/assignees/:id`). The server decides who may and
// refuses a person who already handed in (its sentence is shown).
extension _PieceScreenStatePeople on _PieceScreenState {
  bool get _canManagePeople => WorkSwitch.v2.value && _canEdit;

  Widget _addPeopleButton() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      key: const ValueKey('piece-add-people'),
      onPressed: _busy ? null : _addPeople,
      icon: const Icon(Icons.person_add_alt, size: 18),
      label: const Text('Thêm người'),
    ),
  );

  Widget _removePersonLink(Map<String, dynamic> a) => Align(
    alignment: Alignment.centerRight,
    child: TextButton(
      key: ValueKey('piece-remove-${a['id']}'),
      onPressed: _busy ? null : () => _removePerson(a),
      child: const Text('Bỏ khỏi việc'),
    ),
  );

  Future<void> _addPeople() async {
    final have = {
      for (final a in _assignments)
        if (a['assignee_user_id'] != null) '${a['assignee_user_id']}',
    };
    final picked = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => PeoplePicker(title: 'Thêm người', exclude: have),
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    await _run(
      'Đã thêm ${picked.length} người.',
      () => PieceGiverApi.addPeople(widget.taskId, picked.keys.toList()),
    );
  }

  Future<void> _removePerson(Map<String, dynamic> a) async {
    final name = '${a['teacher_name'] ?? 'người này'}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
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
    if (ok != true || !mounted) return;
    final id = '${a['assignee_user_id'] ?? a['teacher_id']}';
    await _run(
      'Đã bỏ $name khỏi việc.',
      () => PieceGiverApi.removePerson(widget.taskId, id),
    );
  }
}
