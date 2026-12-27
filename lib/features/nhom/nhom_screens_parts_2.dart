part of 'nhom_screens.dart';

extension _NhomScreenStatePart2 on _NhomScreenState {
  Widget _listsTab(VdTokens vd) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        OutlinedButton.icon(
          onPressed: _newList,
          icon: const Icon(Icons.table_chart_outlined),
          label: const Text('Danh sách mới'),
        ),
        const SizedBox(height: 8),
        if (_lists.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                'Chưa có danh sách nào.',
                style: TextStyle(color: vd.inkMuted),
              ),
            ),
          ),
        for (final l in _lists)
          Card(
            elevation: 0,
            color: vd.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: vd.hairline),
            ),
            child: ListTile(
              leading: Icon(Icons.table_rows_outlined, color: vd.accent),
              title: Text(
                '${l['title'] ?? ''}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                l['own_rows_only'] == true
                    ? 'Mỗi người chỉ thấy và điền dòng của mình · ${l['created_by_name'] ?? ''}'
                    : '${l['students'] ?? 0} dòng · ${l['reporters'] ?? 0} người điền · ${l['created_by_name'] ?? ''}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TableScreen(
                      spaceId: widget.spaceId,
                      listId: '${l['id']}',
                      title: '${l['title'] ?? ''}',
                      handIn: tablePiecesOf(_work, '${l['id']}'),
                    ),
                  ),
                );
                _load();
              },
            ),
          ),
      ],
    ),
  );

  /// LAW P-32: admins and the group's own active head add and remove
  /// ordinary members; the server says who (`can_manage_members`).
  bool get _canManageMembers => _one?['can_manage_members'] == true;

  Widget _membersTab(VdTokens vd) {
    final me = AppSession.instance.userId;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        if (_canManageMembers)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              onPressed: _membersBusy ? null : _addMembers,
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Thêm người vào nhóm'),
            ),
          ),
        for (final m in _members)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: vd.accentSoft,
              child: Text(
                _initialOf('${m['full_name'] ?? ''}'),
                style: TextStyle(color: vd.primary),
              ),
            ),
            title: Text('${m['teacher_name'] ?? m['full_name'] ?? ''}'),
            subtitle: Text(m['role'] == 'lead' ? 'Trưởng nhóm' : 'Thành viên'),
            // A head is never removed here (admins do that on Viva).
            trailing:
                _canManageMembers &&
                    m['role'] != 'lead' &&
                    '${m['user_id']}' != me
                ? IconButton(
                    tooltip: 'Bỏ khỏi nhóm',
                    onPressed: _membersBusy ? null : () => _removeMember(m),
                    icon: Icon(
                      Icons.person_remove_outlined,
                      color: vd.inkMuted,
                    ),
                  )
                : null,
          ),
      ],
    );
  }

  Future<void> _addMembers() async {
    final have = {for (final m in _members) '${m['user_id']}'};
    final picked = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => PeoplePicker(
          work: false,
          title: 'Thêm người vào nhóm',
          exclude: have,
        ),
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    _set(() => _membersBusy = true);
    final ids = picked.keys.toList();
    var done = 0; // answered by the server, in order
    var added = 0; // `added: false` = already in the group
    try {
      for (final id in ids) {
        final r = await NhomApi.addMember(widget.spaceId, id);
        done++;
        if (r['added'] != false) added++;
      }
      if (mounted) {
        showSuccessSnack(
          context,
          added == 0
              ? 'Những người này đã ở trong nhóm.'
              : 'Đã thêm $added người vào nhóm.',
        );
      }
    } catch (e) {
      // Stopped at the first refusal: name that person, keep the server's
      // own sentence (e.g. the ring limit and whom to ask), count the rest.
      final who = picked[ids[done]] ?? 'người tiếp theo';
      final left = ids.length - done - 1;
      if (mounted) {
        await _guard(
          context,
          e,
          (m) => showErrorSnack(
            context,
            [
              if (added > 0) 'Đã thêm $added người.',
              'Chưa thêm được $who: $m',
              if (left > 0) '$left người sau chưa được thêm.',
            ].join(' '),
          ),
        );
      }
    } finally {
      if (mounted) _set(() => _membersBusy = false);
    }
    if (mounted) await _load();
  }

  Future<void> _removeMember(Map<String, dynamic> m) async {
    final raw = '${m['teacher_name'] ?? m['full_name'] ?? ''}'.trim();
    final name = raw.isEmpty ? 'người này' : raw;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Bỏ $name khỏi nhóm?'),
        content: const Text(
          'Họ sẽ không còn là thành viên của nhóm. '
          'Việc đã giao cho họ không bị xoá.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Thôi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Bỏ khỏi nhóm'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _set(() => _membersBusy = true);
    try {
      await NhomApi.removeMember(widget.spaceId, '${m['user_id']}');
      if (mounted) showSuccessSnack(context, 'Đã bỏ $name khỏi nhóm.');
    } catch (e) {
      if (mounted) await _guard(context, e, (s) => showErrorSnack(context, s));
    } finally {
      if (mounted) _set(() => _membersBusy = false);
    }
    if (mounted) await _load();
  }
}

/// "Giao việc" inside a group: title, note, hạn, who (default: everyone else).
class GiveWorkScreen extends StatefulWidget {
  final String spaceId;
  final List<Map<String, dynamic>> people;

  /// The group's tables; one may be linked so each receiver fills a row.
  final List<Map<String, dynamic>> lists;
  const GiveWorkScreen({
    super.key,
    required this.spaceId,
    required this.people,
    this.lists = const [],
  });

  @override
  State<GiveWorkScreen> createState() => _GiveWorkScreenState();
}

class _GiveWorkScreenState extends State<GiveWorkScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  DateTime? _due;
  late final Set<String> _picked = widget.people
      .map((p) => '${p['user_id']}')
      .toSet();
  bool _busy = false;
  String? _listId;
  bool get _dirty =>
      [_title, _desc].any((c) => c.text.trim().isNotEmpty) ||
      [_due, _listId].any((x) => x != null) ||
      _picked.length != widget.people.length;
  Future<bool> _leave() async {
    if (!_dirty) return true;
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bỏ việc đang soạn?'),
        actions: [
          for (final (t, v) in [('Bỏ', true), ('Tiếp tục soạn', false)])
            TextButton(onPressed: () => Navigator.pop(c, v), child: Text(t)),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _back(bool didPop, Object? _) async {
    if (!didPop && await _leave() && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      initialDate: now.add(const Duration(days: 2)),
    );
    if (d != null) setState(() => _due = DateTime(d.year, d.month, d.day, 17));
  }

  Future<void> _send() async {
    if (_title.text.trim().isEmpty || _picked.isEmpty) return;
    setState(() => _busy = true);
    try {
      await NhomApi.giveWork(
        widget.spaceId,
        title: _title.text.trim(),
        description: _desc.text.trim(),
        dueAt: _due,
        assigneeIds: _picked.length == widget.people.length
            ? null
            : _picked.toList(),
        listId: _listId,
      );
      if (!mounted) return;
      showSuccessSnack(context, 'Đã giao việc cho ${_picked.length} người.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) await _guard(context, e, (m) => showErrorSnack(context, m));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _back,
      child: Scaffold(
        backgroundColor: vd.bg,
        appBar: AppBar(title: const Text('Giao việc trong nhóm')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Tên việc',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _desc,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Mô tả (không bắt buộc)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickDue,
              icon: const Icon(Icons.event),
              label: Text(
                _due == null ? 'Chọn hạn' : dueLabel(_due!.toIso8601String()),
              ),
            ),
            if (widget.lists.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _listId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Bảng cần điền (không bắt buộc)',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Không gắn bảng'),
                  ),
                  for (final l in widget.lists)
                    DropdownMenuItem(
                      value: '${l['id']}',
                      child: Text(
                        '${l['title'] ?? ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _listId = v),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'GIAO CHO (${_picked.length}/${widget.people.length})',
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w700,
                color: vd.inkMuted,
              ),
            ),
            for (final p in widget.people)
              CheckboxListTile(
                value: _picked.contains('${p['user_id']}'),
                onChanged: (v) => setState(
                  () => v == true
                      ? _picked.add('${p['user_id']}')
                      : _picked.remove('${p['user_id']}'),
                ),
                title: Text('${p['teacher_name'] ?? p['full_name'] ?? ''}'),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _send,
              child: Text(_busy ? 'Đang giao…' : 'Giao việc'),
            ),
          ],
        ),
      ),
    );
  }
}

/// First letter of the last word of a name; "?" for an empty or blank name.
String _initialOf(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  final last = words.isEmpty ? '' : words.last;
  return last.isEmpty ? '?' : last.characters.first;
}
