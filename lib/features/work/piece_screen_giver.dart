part of 'piece_screen.dart';

// The giver's extras on a piece: Lời khen after Duyệt (piece_praise.dart),
// Sửa (piece_edit_sheet.dart) and Nhắc for the whole piece. The server
// decides each; its sentence is shown.
extension _PieceScreenStateGiver on _PieceScreenState {
  /// Duyệt, then (if it went through) offer Lời khen once under that person.
  Future<void> _approveAndOffer(Map<String, dynamic> a) async {
    final id = '${a['id']}';
    await _approve(a);
    if (!mounted) return;
    final now = _assignments.where((x) => '${x['id']}' == id);
    final done = now.isNotEmpty && '${now.first['status']}' == 'done';
    final act = _act['approve:$id'];
    if (done && (act == null || act == 'done')) {
      _set(() => _praiseOpen.add(id));
    }
  }

  Widget _praiseOffer(Map<String, dynamic> a) {
    final id = '${a['id']}';
    if (!_praiseOpen.contains(id)) return const SizedBox.shrink();
    return PiecePraiseCard(
      key: ValueKey('praise-$id'),
      taskId: widget.taskId,
      assignmentId: id,
      name: '${a['teacher_name'] ?? 'người này'}',
      count: _assignments.where((x) => x['status'] != 'cancelled').length,
      onClose: (sent) {
        _set(() => _praiseOpen.remove(id));
        if (sent) {
          showSuccessSnack(
            context,
            'Đã gửi lời khen · hiện trong Bình luận của việc',
          );
          _load(quiet: true);
        }
      },
    );
  }

  /// Whether Sửa and Đổi hạn are offered (the server still decides).
  bool get _canEdit =>
      _task != null && (_iGave || AppSession.instance.canAssign);

  /// Đổi hạn: only the deadline, day and time; `PATCH /v1/tasks/:id`.
  Future<void> _changeDue() async {
    final t = _task!;
    final now = vnWallOfIso(t['due_at']);
    final picked = await pickDueDateTime(context, initial: now);
    if (picked == null || !mounted) return;
    if (now != null && dueWallLabel(picked) == dueWallLabel(now)) return;
    await _run(
      'Đã đổi hạn: ${dueWallLabel(picked)}.',
      () => PieceGiverApi.edit(widget.taskId, {'due_at': vnDueIso(picked)}),
    );
  }

  /// Huỷ việc: the creator's, while someone's part is open and nobody has
  /// ever handed in (the server re-checks both).
  bool get _canCancel =>
      _iGave &&
      _assignments.any((a) => a['status'] != 'cancelled') &&
      !_assignments.any(
        (a) =>
            const {'submitted', 'in_review', 'done'}.contains(a['status']) ||
            ((a['submission_attempts'] as List?) ?? const []).isNotEmpty,
      );

  /// App-bar actions for the giver; the server still decides (its 403 shows).
  List<Widget> _giverActions() {
    final t = _task;
    if (t == null) return const [];
    final edit = _canEdit;
    // Group tasks only (the server: "việc trong nhóm"); who is the giver or a
    // head is the server's call, so the phone offers it to the giver.
    final remind = _iGave && t['space_id'] != null;
    return [
      if (edit)
        TextButton(
          key: const ValueKey('piece-edit'),
          onPressed: _busy ? null : _editPiece,
          // On the header: the default button colour is unreadable there.
          child: Text('Sửa', style: TextStyle(color: context.vd.onHeader)),
        ),
      if (remind)
        PopupMenuButton<String>(
          key: const ValueKey('piece-more'),
          onSelected: (_) => _remindAll(),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'remind', child: Text('Nhắc người chưa xong')),
          ],
        ),
    ];
  }

  /// Sửa: the one place for the text, the deadline, the people and Huỷ việc.
  Future<void> _editPiece() async {
    final t = _task!;
    final result = await PieceEditSheet.show(
      context,
      taskId: widget.taskId,
      title: '${t['title'] ?? ''}',
      description: t['description'] as String?,
      dueAt: t['due_at'] as String?,
      // People management stays behind the Build 2 switch.
      people: () => WorkSwitch.v2.value ? _assignments : null,
      canCancel: () => _canCancel,
      changePeople: _changePeople,
      reload: () => _load(quiet: true),
    );
    if (!mounted) return;
    if (result == true) {
      showSuccessSnack(context, 'Đã huỷ việc.');
      // Back to the list, which reloads; opened on its own, reload here.
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        await _load(quiet: true);
      }
    } else if (result is Map<String, dynamic> && result.isNotEmpty) {
      await _run(
        'Đã lưu thay đổi.',
        () => PieceGiverApi.edit(widget.taskId, result),
      );
    }
  }

  /// Adding or removing applies at once; the answer is the server's refusal,
  /// for the sheet to show, or null.
  Future<String?> _changePeople(
    String done,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      if (!mounted) return null;
      showSuccessSnack(context, done);
      await _load(quiet: true);
      return null;
    } on EmsException catch (e) {
      if (!mounted) return null;
      if (e.statusCode == 401) {
        handleCrmAuthError(context, e);
        return null;
      }
      await _load(quiet: true);
      return e.message;
    } catch (_) {
      return 'Không kết nối được máy chủ.';
    }
  }

  Future<void> _remindAll() async {
    try {
      final n = await PieceGiverApi.remindAll(widget.taskId);
      if (mounted) showSuccessSnack(context, 'Đã nhắc $n người chưa xong.');
    } on EmsException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        handleCrmAuthError(context, e);
        return;
      }
      showErrorSnack(context, e.message);
    } catch (_) {
      if (mounted) {
        showErrorSnack(context, 'Không gửi được lời nhắc. Thử lại sau.');
      }
    }
  }
}
