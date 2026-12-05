part of 'piece_screen.dart';

extension _PieceScreenStatePart1 on _PieceScreenState {
  String? get _me => AppSession.instance.userId;

  String? get _myTeacherId => AppSession.instance.teacherId;

  /// [quiet]: a reload after a failed action; its own failure says nothing.
  Future<void> _load({bool quiet = false}) async {
    try {
      final t = await WorkApi.task(widget.taskId);
      final c = await WorkApi.comments(
        widget.taskId,
      ).catchError((_) => <Map<String, dynamic>>[]);
      if (mounted) {
        _set(() {
          _task = t;
          _comments = c;
          _error = null;
        });
      }
    } on EmsException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        handleCrmAuthError(context, e);
        return;
      }
      if (quiet) return;
      if (_task == null) {
        _set(() => _error = e.message);
      } else {
        showErrorSnack(context, e.message);
      }
    }
  }

  // Hand-ins waiting for a check first, then open parts, then finished ones.
  List<Map<String, dynamic>> get _assignments {
    final list = ((_task?['assignments'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .toList();
    int rank(Map a) => switch ('${a['status']}') {
      'submitted' || 'in_review' => 0,
      'in_progress' || 'blocked' => 1,
      'assigned' => 2,
      _ => 3,
    };
    list.sort((a, b) => rank(a).compareTo(rank(b)));
    return list;
  }

  bool get _iGave => _task != null && '${_task!['created_by']}' == _me;

  Map<String, dynamic>? get _mine {
    for (final a in _assignments) {
      if ('${a['assignee_user_id']}' == _me ||
          (_myTeacherId != null && '${a['teacher_id']}' == _myTeacherId)) {
        return a;
      }
    }
    return null;
  }

  Future<void> _action(
    String key,
    Future<void> Function() fn, {
    String? leave,
  }) async {
    _set(() {
      _act[key] = 'busy';
      _retry[key] = () => _action(key, fn, leave: leave);
    });
    try {
      await fn();
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      _set(() => _act[key] = 'done');
      final m = VdMotion.of(context);
      await Future.delayed(
        m.reduced ? Duration.zero : const Duration(milliseconds: 450),
      );
      if (!mounted) return;
      if (leave != null) {
        _set(() => _leaving.add(leave));
        await Future.delayed(m.standard);
      }
      if (!mounted) return;
      await _load();
      if (mounted) {
        _set(() {
          _act.remove(key);
          _retry.remove(key);
          _leaving.remove(leave);
        });
      }
    } on EmsException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        handleCrmAuthError(context, e);
        return;
      }
      _set(() => _act[key] = e.message);
      unawaited(_load(quiet: true));
    } catch (_) {
      if (mounted) {
        _set(() => _act[key] = 'Không kết nối được máy chủ.');
        unawaited(_load(quiet: true));
      }
    }
  }

  /// A button that answers its own action: spinner, then a check.
  Widget _actButton(
    String key,
    String label,
    VoidCallback onPressed, {
    bool filled = false,
    IconData? icon,
  }) {
    final st = _act[key];
    final busy = st == 'busy';
    final done = st == 'done';
    final Widget child = AnimatedSwitcher(
      duration: VdMotion.of(context).quick,
      child: busy
          ? const SizedBox(
              key: ValueKey('b'),
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : done
          ? const Icon(Icons.check, key: ValueKey('d'), size: 20)
          : Row(
              key: const ValueKey('l'),
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18),
                  const SizedBox(width: 6),
                ],
                Text(label),
              ],
            ),
    );
    final press = (busy || done) ? () {} : onPressed;
    return filled
        ? FilledButton(onPressed: press, child: child)
        : OutlinedButton(onPressed: press, child: child);
  }

  /// One line under a card's buttons when an action failed, with a retry.
  Widget _actError(
    VdTokens vd,
    List<String> keys, {
    Map<String, dynamic>? mine,
  }) {
    for (final k in keys) {
      final st = _act[k];
      final emptyRow =
          mine != null &&
          st != null &&
          _linkedListId != null &&
          st.contains('chưa điền dòng của mình');
      if (emptyRow) {
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(st, style: TextStyle(color: vd.danger, fontSize: 13)),
              const SizedBox(height: 6),
              FilledButton.tonalIcon(
                key: const ValueKey('open-my-row'),
                onPressed: () => _openMyRow(mine),
                icon: const Icon(Icons.edit_note, size: 18),
                label: const Text('Mở dòng của bạn'),
              ),
            ],
          ),
        );
      }
      if (st != null && st != 'busy' && st != 'done') {
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  st,
                  style: TextStyle(color: vd.danger, fontSize: 13),
                ),
              ),
              TextButton(
                onPressed: () => _retry[k]?.call(),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        );
      }
    }
    return const SizedBox.shrink();
  }

  Future<void> _run(String done, Future<void> Function() action) async {
    _set(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      showSuccessSnack(context, done);
      await _load();
    } on EmsException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        handleCrmAuthError(context, e);
        return;
      }
      showErrorSnack(context, e.message);
    } finally {
      if (mounted) _set(() => _busy = false);
    }
  }

  Future<String?> _ask({
    required String title,
    required String hint,
    required String action,
    bool required = true,
    String initial = '',
  }) {
    final ctrl = TextEditingController(text: initial);
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.of(ctx).viewInsets.bottom +
              MediaQuery.paddingOf(ctx).bottom +
              16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              maxLines: 3,
              maxLength: 300,
              decoration: InputDecoration(
                hintText: hint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: ctrl,
              builder: (ctx, v, _) {
                final ok = !required || v.text.trim().isNotEmpty;
                return FilledButton(
                  onPressed: ok
                      ? () => Navigator.pop(ctx, ctrl.text.trim())
                      : null,
                  child: Text(action),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Duyệt, then the level chosen beforehand (if any) is saved by the same
  /// call as a press after Duyệt. A score the server refuses never undoes the
  /// Duyệt: its sentence shows under the person.
  Future<void> _approve(Map<String, dynamic> a) async {
    final id = '${a['id']}';
    final held = _heldScore(a);
    String? saved;
    String? unsaved;
    await _action('approve:$id', () async {
      await WorkApi.approve(widget.taskId, id, '${a['status']}');
      if (held == null) return;
      _prescore.remove(id);
      try {
        final r = await WorkApi.score(widget.taskId, id, held);
        try {
          final s = r['score'];
          saved = s is Map
              ? 'Đã duyệt và lưu mức ${scoreChipText(s)}'
              : 'Đã duyệt và lưu mức độ.';
        } catch (_) {
          saved = 'Đã duyệt và lưu mức độ.';
        }
      } on EmsException catch (e) {
        if (e.statusCode == 401) rethrow;
        unsaved = e.message;
      } catch (_) {
        unsaved = 'Mất kết nối. Bấm lại một mức để lưu.';
      }
    }, leave: id);
    if (!mounted) return;
    if (saved != null) showSuccessSnack(context, saved!);
    if (unsaved != null) {
      showErrorSnack(context, 'Đã duyệt, nhưng mức độ chưa lưu: $unsaved');
      _set(
        () => _act['score:$id'] = 'Đã duyệt, nhưng mức độ chưa lưu: $unsaved',
      );
    }
  }

  /// One press saves the score; another press changes it. Never blocks
  /// anything: Duyệt is already done when the picker shows.
  Future<void> _score(Map<String, dynamic> a, int n) async {
    final id = '${a['id']}';
    final key = 'score:$id';
    if (_act[key] == 'busy') return;
    _set(() => _act[key] = 'busy');
    final Map<String, dynamic> r;
    try {
      r = await WorkApi.score(widget.taskId, id, n);
    } on EmsException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        handleCrmAuthError(context, e);
        return;
      }
      _set(() => _act[key] = e.message);
      return;
    } catch (_) {
      if (mounted) {
        _set(() => _act[key] = 'Mất kết nối, chưa lưu được. Bấm lại.');
      }
      return;
    }
    // Saved. Nothing below may report it as unsaved.
    if (!mounted) return;
    String msg;
    try {
      msg = scoreSavedText(r);
    } catch (_) {
      msg = 'Đã lưu mức độ.';
    }
    HapticFeedback.mediumImpact();
    showSuccessSnack(context, msg);
    _set(() => _scoreOpen.remove(id));
    await _load(quiet: true);
    if (mounted) _set(() => _act.remove(key));
  }

  Future<void> _giveBack(Map<String, dynamic> a) async {
    final note = await _ask(
      title: 'Trả lại cho ${a['teacher_name'] ?? 'người này'}',
      hint: 'Một câu: cần sửa gì',
      action: 'Trả lại',
    );
    if (note == null || note.isEmpty) return;
    await _action(
      'return:${a['id']}',
      () => WorkApi.giveBack(widget.taskId, '${a['id']}', note),
      leave: '${a['id']}',
    );
  }

  Future<void> _nudge(Map<String, dynamic> a) async {
    final msg = await _ask(
      title: 'Nhắc ${a['teacher_name'] ?? 'người này'}',
      hint: 'Câu nhắc của cô (để trống: câu nhắc mặc định)',
      action: 'Gửi lời nhắc',
      required: false,
    );
    if (msg == null) return;
    await _action(
      'nudge:${a['id']}',
      () => WorkApi.nudge(widget.taskId, '${a['id']}', msg),
    );
  }

  Future<void> _delegate() async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DelegateScreen(
          taskId: widget.taskId,
          pieceTitle: '${_task?['title'] ?? ''}',
        ),
      ),
    );
    if (done == true) await _load();
  }
}
