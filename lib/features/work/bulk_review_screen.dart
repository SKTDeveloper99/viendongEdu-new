import 'package:flutter/material.dart';

import '../../components/vd_loader.dart';
import '../../services/crm_api_service.dart' show EmsException;
import 'bulk_review_api.dart';
import '../../theme/vd_tokens.dart';
import '../../utils/snack.dart';
import 'work_api.dart' show whenLabel;

/// "Duyệt nhiều": the hand-ins I may review, ticked and approved together
/// (`GET /v1/tasks/review-queue`, `POST /v1/tasks/review-queue/bulk` — the
/// web's Duyệt page). The server checks each item for me exactly as for a
/// single Duyệt; a refused item is named, never dropped. Duty reports and
/// group pieces that need two signatures are not offered here.
class BulkReviewScreen extends StatefulWidget {
  const BulkReviewScreen({super.key});

  @override
  State<BulkReviewScreen> createState() => _BulkReviewScreenState();
}

class _Item {
  final String taskId;
  final String assignmentId;
  final String title;
  final String person;
  final String when;
  _Item(this.taskId, this.assignmentId, this.title, this.person, this.when);
}

class _BulkReviewScreenState extends State<BulkReviewScreen> {
  List<_Item>? _items;
  String? _error;
  int _max = 50;
  final _picked = <String>{}; // assignment ids
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final b = await BulkReviewApi.queue();
      final items = <_Item>[];
      for (final g in BulkReviewApi.rows(b['groups'])) {
        for (final it in BulkReviewApi.rows(g['items'])) {
          if (it['bulk_ok'] == false) continue;
          items.add(
            _Item(
              '${g['task_id']}',
              '${it['assignment_id']}',
              '${g['title'] ?? ''}',
              '${it['person_name'] ?? '—'}',
              whenLabel(it['submitted_at']),
            ),
          );
        }
      }
      final m = b['max_batch'];
      if (!mounted) return;
      setState(() {
        _items = items;
        _max = m is int && m > 0 ? m : 50;
        _error = null;
        _picked.removeWhere((id) => !items.any((i) => i.assignmentId == id));
      });
    } on EmsException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e.statusCode == 403
            ? 'Duyệt nhiều chưa mở cho tài khoản này. Duyệt từng việc trong '
                  'màn hình của việc.'
            : e.message,
      );
    }
  }

  Future<void> _approve() async {
    final items = _items!.where((i) => _picked.contains(i.assignmentId));
    setState(() => _busy = true);
    try {
      final r = await BulkReviewApi.approve([
        for (final i in items) (taskId: i.taskId, assignmentId: i.assignmentId),
      ]);
      final failed = BulkReviewApi.rows(r['failed']);
      final done = (r['done_count'] as num?)?.toInt() ?? 0;
      if (!mounted) return;
      if (failed.isEmpty) {
        showSuccessSnack(context, 'Đã duyệt $done bài.');
      } else {
        showErrorSnack(
          context,
          'Đã duyệt $done bài, ${failed.length} bài chưa duyệt được: '
          '${failed.first['error'] ?? ''}',
        );
      }
      _picked.clear();
      await _load();
    } on EmsException catch (e) {
      if (mounted) showErrorSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final items = _items;
    final n = _picked.length;
    return Scaffold(
      backgroundColor: vd.bg,
      appBar: AppBar(
        title: const Text('Duyệt nhiều'),
        actions: [
          if (items != null && items.isNotEmpty)
            TextButton(
              key: const ValueKey('bulk-all'),
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      if (n == items.length || n >= _max) {
                        _picked.clear();
                      } else {
                        _picked
                          ..clear()
                          ..addAll(items.take(_max).map((i) => i.assignmentId));
                      }
                    }),
              child: Text(
                n > 0 ? 'Bỏ chọn' : 'Chọn tất cả',
                style: TextStyle(color: vd.onHeader),
              ),
            ),
        ],
      ),
      bottomNavigationBar: n == 0
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  key: const ValueKey('bulk-approve'),
                  onPressed: _busy ? null : _approve,
                  child: Text(_busy ? 'Đang duyệt…' : 'Duyệt $n bài'),
                ),
              ),
            ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, textAlign: TextAlign.center),
              ),
            )
          : items == null
          ? const Center(child: VdLoader())
          : items.isEmpty
          ? Center(
              child: Text(
                'Không có bài nộp nào chờ duyệt.',
                style: TextStyle(color: vd.inkMuted),
              ),
            )
          : ListView(
              children: [
                for (final i in items)
                  CheckboxListTile(
                    key: ValueKey('bulk-${i.assignmentId}'),
                    value: _picked.contains(i.assignmentId),
                    onChanged: _busy
                        ? null
                        : (v) => setState(() {
                            if (v == true) {
                              if (_picked.length >= _max) {
                                showErrorSnack(
                                  context,
                                  'Mỗi lần tối đa $_max bài.',
                                );
                                return;
                              }
                              _picked.add(i.assignmentId);
                            } else {
                              _picked.remove(i.assignmentId);
                            }
                          }),
                    title: Text(
                      i.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      [
                        i.person,
                        if (i.when.isNotEmpty) 'nộp ${i.when}',
                      ].join(' · '),
                    ),
                  ),
              ],
            ),
    );
  }
}
