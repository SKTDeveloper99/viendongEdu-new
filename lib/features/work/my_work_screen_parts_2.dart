part of 'my_work_screen.dart';

/// "Việc phối hợp": work where I am a partner (người phối hợp). Hidden when
/// the list is empty or the server has no such route.
extension _MyWorkScreenStatePart2 on _MyWorkScreenState {
  Future<void> _loadPartnered() async {
    try {
      final p = await PartnerApi.partnered();
      if (mounted) _set(() => _partnered = p);
    } catch (_) {
      // A failure here must never hide the main lists.
    }
  }

  Widget _partnerSection() {
    final rows = _partnered;
    if (rows == null || rows.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      key: const PageStorageKey('fold-partnered'),
      tilePadding: EdgeInsets.zero,
      title: Text('Việc phối hợp (${rows.length})'),
      subtitle: const Text('Bạn đi cùng, không phải người làm chính'),
      children: [for (final t in rows) _partnerCard(t)],
    );
  }

  Widget _partnerCard(Map<String, dynamic> t) {
    final id = '${t['task_id']}';
    final people = ((t['main_people'] as List?) ?? const [])
        .whereType<Map>()
        .toList();
    final allDone =
        people.isNotEmpty &&
        people.every(
          (p) => p['status'] == 'done' || p['status'] == 'cancelled',
        );
    final muted = _muted.contains(id);
    return GestureDetector(
      onLongPress: () => _partnerMenu(id, muted),
      child: _Card(
        title: '${t['title'] ?? ''}',
        lines: [
          'Từ ${t['created_by_name'] ?? '—'}',
          if (people.isNotEmpty)
            'Người làm: ${people.map((p) => p['name'] ?? '—').join(', ')}',
          if (muted) 'Đã tắt thông báo',
        ],
        chip: allDone ? 'Đã xong' : 'Đang làm',
        chipTone: allDone ? _Tone.success : _Tone.info,
        trailing: dueLabel(t['due_at']),
        onTap: () => _open(id),
      ),
    );
  }

  Future<void> _partnerMenu(String id, bool muted) async {
    final on = await showModalBottomSheet<bool>(
      context: context,
      builder: (c) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.notifications_off_outlined),
              title: const Text('Tắt thông báo việc này'),
              onTap: () => Navigator.pop(c, true),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: const Text('Bật lại'),
              onTap: () => Navigator.pop(c, false),
            ),
          ],
        ),
      ),
    );
    if (on == null) return;
    try {
      final now = await PartnerApi.setMute(id, on);
      if (mounted) _set(() => now ? _muted.add(id) : _muted.remove(id));
    } on EmsException catch (e) {
      if (mounted) showErrorSnack(context, e.message);
    }
  }
}
