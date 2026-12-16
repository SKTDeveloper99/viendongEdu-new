part of 'piece_screen.dart';

extension _PieceScreenStatePart3 on _PieceScreenState {
  Widget _personCard(
    VdTokens vd,
    Map<String, dynamic> a,
    String s,
    bool open,
    bool review,
    Map? last,
    List<Map> handedFiles,
    int returned,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: vd.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: review ? vd.warning : vd.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${a['teacher_name'] ?? '—'}',
                  style: TextStyle(fontWeight: FontWeight.w600, color: vd.ink),
                ),
              ),
              Text(
                statusLabel(
                  s,
                  acknowledged: a['acknowledged_at'] != null,
                  returned: returned,
                ),
                style: TextStyle(
                  color: _statusColor(vd, s),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          if (a['submitted_at'] != null ||
              returned > 0 ||
              a['is_overdue'] == true)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                [
                  if (a['submitted_at'] != null)
                    'nộp lúc ${whenLabel(a['submitted_at'])}',
                  if (returned > 0) 'đã trả lại $returned lần',
                  if (a['is_overdue'] == true) 'quá hạn',
                ].join(' · '),
                style: TextStyle(color: vd.inkMuted, fontSize: 12),
              ),
            ),
          if (last != null && '${last['note'] ?? ''}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '“${last['note']}”',
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: vd.ink, fontStyle: FontStyle.italic),
              ),
            ),
          for (final f in handedFiles) _fileRow(vd, f),
          ..._scoreBlock(a),
          if (_iGave && open)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (review)
                    _actButton(
                      'approve:${a['id']}',
                      _heldScore(a) == null
                          ? 'Duyệt'
                          : 'Duyệt · mức ${scoreText(_heldScore(a)!)}',
                      () => _approveAndOffer(a),
                      filled: true,
                    ),
                  if (review)
                    _actButton(
                      'return:${a['id']}',
                      'Trả lại',
                      () => _giveBack(a),
                    ),
                  if (!review)
                    _actButton(
                      'nudge:${a['id']}',
                      'Nhắc',
                      () => _nudge(a),
                      icon: Icons.notifications_active_outlined,
                    ),
                ],
              ),
            ),
          _actError(vd, [
            'approve:${a['id']}',
            'return:${a['id']}',
            'nudge:${a['id']}',
          ]),
          if (_canManagePeople) _removePersonLink(a),
          _praiseOffer(a),
        ],
      ),
    );
  }

  /// The level held for this person before Duyệt, if the picker is showing.
  int? _heldScore(Map<String, dynamic> a) =>
      _iGave && scoreShowOf(a) == ScoreShow.prescore
      ? _prescore['${a['id']}']
      : null;

  /// Mức độ hoàn thành on an approved person (LAW T-68), as the server
  /// attached it: the chip, the approver's picker, or "Chưa chấm".
  List<Widget> _scoreBlock(Map<String, dynamic> a) {
    final id = '${a['id']}';
    final st = _act['score:$id'];
    final busy = st == 'busy';
    final err = (st != null && !busy) ? st : null;
    final levels = scoreLevelsOf(_task);
    final name = '${a['teacher_name'] ?? ''}';
    switch (scoreShowOf(a)) {
      case ScoreShow.none:
        return const [];
      case ScoreShow.prescore:
        // Only beside a Duyệt button: the giver, as on the buttons below.
        if (!_iGave) return const [];
        return [
          ScorePicker(
            name: name,
            levels: levels,
            prescore: true,
            pending: _prescore[id],
            onPick: (n) => _set(() {
              if (_prescore[id] == n) {
                _prescore.remove(id);
              } else {
                _prescore[id] = n;
              }
            }),
          ),
        ];
      case ScoreShow.unscored:
        return [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Chưa chấm mức độ',
              style: TextStyle(fontSize: 12, color: context.vd.inkMuted),
            ),
          ),
        ];
      case ScoreShow.picker:
        return [
          ScorePicker(
            name: name,
            levels: levels,
            busy: busy,
            error: err,
            onPick: (n) => _score(a, n),
          ),
        ];
      case ScoreShow.chip:
        final score = (a['score'] as Map).cast<String, dynamic>();
        final mayChange = a['can_score'] == true;
        return [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ScoreChip(
                score: score,
                onTap: mayChange && !_scoreOpen.contains(id)
                    ? () => _set(() => _scoreOpen.add(id))
                    : null,
              ),
            ),
          ),
          if (mayChange && _scoreOpen.contains(id))
            ScorePicker(
              name: name,
              levels: levels,
              current: score,
              busy: busy,
              error: err,
              onPick: (n) => _score(a, n),
              onClose: busy
                  ? null
                  : () => _set(() {
                      _scoreOpen.remove(id);
                      _act.remove('score:$id');
                    }),
            ),
        ];
    }
  }

  Widget _myPart(VdTokens vd, Map<String, dynamic> a) {
    final s = '${a['status']}';
    // Locked like the web: three returns, or a week past the deadline.
    final locked = (s == 'assigned' || s == 'in_progress' || s == 'blocked')
        ? workLockReason(a, dueAt: _task?['due_at'])
        : null;
    final canAct = locked == null && (s == 'assigned' || s == 'in_progress');
    final returned = asInt(a['returned_count']);
    final lastReturn = ((a['history'] as List?) ?? const [])
        .cast<Map>()
        .where((h) => h['event'] == 'returned')
        .lastOrNull;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: vd.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: vd.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            statusLabel(
              s,
              acknowledged: a['acknowledged_at'] != null,
              returned: returned,
            ),
            style: TextStyle(
              color: _statusColor(vd, s),
              fontWeight: FontWeight.w700,
            ),
          ),
          if (s == 'in_progress' &&
              lastReturn != null &&
              '${lastReturn['note'] ?? ''}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Lý do trả lại: ${lastReturn['note']}',
                style: TextStyle(color: vd.danger),
              ),
            ),
          if (locked != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(locked, style: TextStyle(color: vd.inkMuted)),
            ),
          // My own handed-in files, so I can open what I sent.
          for (final f in _myFiles(a)) _fileRow(vd, f),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (taskShowsReceipt &&
                  s == 'assigned' &&
                  a['acknowledged_at'] == null)
                _actButton(
                  'ack:${a['id']}',
                  'Đã nhận',
                  () => _action(
                    'ack:${a['id']}',
                    () => WorkApi.acknowledge('${a['id']}'),
                  ),
                ),
              if (canAct)
                _actButton(
                  'handin:${a['id']}',
                  'Nộp',
                  () => _handIn(a),
                  filled: true,
                ),
              // Overlord slice: pass part of this piece to others, from here.
              // The server allows it only in the Triển khai trial
              // (week-calendar-service.js assertTrial): no dead button.
              if (canAct && AppSession.instance.trienKhai)
                OutlinedButton.icon(
                  onPressed: _delegate,
                  icon: const Icon(Icons.call_split, size: 18),
                  label: const Text('Giao một phần'),
                ),
            ],
          ),
          _actError(vd, ['ack:${a['id']}', 'handin:${a['id']}'], mine: a),
        ],
      ),
    );
  }

  Widget _comment(VdTokens vd, Map<String, dynamic> c) {
    final who =
        c['author_name'] ??
        c['user_name'] ??
        c['full_name'] ??
        c['created_by_name'] ??
        '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$who · ${whenLabel(c['created_at'])}',
            style: TextStyle(color: vd.inkMuted, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text('${c['body'] ?? ''}', style: TextStyle(color: vd.ink)),
        ],
      ),
    );
  }

  /// Files on my part: from the part itself, else the piece's files tagged
  /// with my part's id (a receiver's view may carry them either way).
  List<Map> _myFiles(Map<String, dynamic> a) {
    final seen = <String>{};
    return [
      ...((a['attachments'] as List?) ?? const []),
      ...((_task?['attachments'] as List?) ?? const []).where(
        (f) => '${(f as Map)['assignment_id']}' == '${a['id']}',
      ),
    ].cast<Map>().where((f) => seen.add('${f['id']}')).toList();
  }
}
