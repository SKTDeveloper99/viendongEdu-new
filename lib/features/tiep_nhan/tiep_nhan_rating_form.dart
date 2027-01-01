import 'package:flutter/material.dart';

import '../../data/tiep_nhan_repository.dart';
import '../../services/offline_snapshot.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_models.dart';
import 'tiep_nhan_ui.dart';

const _tags = <(String, String)>[
  ('nhanh', 'Nhanh'),
  ('than_thien', 'Thân thiện'),
  ('huong_dan_ro', 'Hướng dẫn rõ'),
  ('cho_lau', 'Phải chờ lâu'),
  ('thai_do_chua_tot', 'Thái độ chưa tốt'),
];

/// "Việc của bạn đã xong chưa?": verdict, stars, tags and a comment.
class TiepNhanRatingForm extends StatefulWidget {
  final TiepNhanTicket ticket;
  final TiepNhanRepository repo;
  final VoidCallback onDone;

  /// Chat v2: the verdict was already chosen, so only stars are asked.
  final bool? presetDone;

  /// Chat v2: keeps the typed comment until it is sent.
  final String? draftKey;
  const TiepNhanRatingForm({
    super.key,
    required this.ticket,
    required this.repo,
    required this.onDone,
    this.presetDone,
    this.draftKey,
  });

  @override
  State<TiepNhanRatingForm> createState() => _TiepNhanRatingFormState();
}

class _TiepNhanRatingFormState extends State<TiepNhanRatingForm> {
  late bool? _done = widget.presetDone;
  int _stars = 0;
  final _tagSet = <String>{};
  final _comment = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.draftKey != null) _restore(widget.draftKey!);
  }

  Future<void> _restore(String key) async {
    final saved = (await OfflineSnapshot.loadDraft(key))?.data;
    if (mounted && saved is String && _comment.text.isEmpty) {
      setState(() => _comment.text = saved);
    }
  }

  void _keep(String text) {
    final key = widget.draftKey;
    if (key != null) OfflineSnapshot.saveDraft(key, text);
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  bool get _needsComment => _done == false || (_stars > 0 && _stars <= 2);
  bool get _ready =>
      _done != null &&
      _stars > 0 &&
      (!_needsComment || _comment.text.trim().isNotEmpty);

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await widget.repo.verdict(
        widget.ticket.id,
        done: _done!,
        rating: _stars,
        tags: [
          for (final t in _tags)
            if (_tagSet.contains(t.$1)) t.$1,
        ],
        comment: _comment.text.trim(),
      );
      _keep('');
      if (!mounted) return;
      tiepNhanSnack(context, 'Cảm ơn bạn đã đánh giá.');
      widget.onDone();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      tiepNhanSnack(context, tiepNhanErrorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.presetDone == null) ...[
        Text(
          'Việc của bạn đã xong chưa?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: vd.ink,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _verdict('Đã xong', true)),
            const SizedBox(width: 10),
            Expanded(child: _verdict('Chưa xong', false)),
          ],
        ),
        const SizedBox(height: 16),
        ],
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 38,
                tooltip: '$i sao',
                onPressed: () => setState(() => _stars = i),
                icon: Icon(
                  i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: i <= _stars ? vd.warning : vd.inkFaint,
                ),
              ),
          ],
        ),
        Text(
          'Đánh giá của bạn giúp nhà trường phục vụ tốt hơn.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: vd.inkMuted),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (key, label) in _tags)
              FilterChip(
                label: Text(label),
                selected: _tagSet.contains(key),
                onSelected: (on) =>
                    setState(() => on ? _tagSet.add(key) : _tagSet.remove(key)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _comment,
          maxLines: 3,
          onChanged: (v) {
            _keep(v);
            setState(() {});
          },
          decoration: InputDecoration(
            labelText: _needsComment ? 'Nhận xét (bắt buộc)' : 'Nhận xét',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: _ready && !_busy ? _submit : null,
          child: const Text('Gửi đánh giá'),
        ),
      ],
    );
  }

  Widget _verdict(String label, bool done) {
    final on = _done == done;
    return on
        ? FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () => setState(() => _done = done),
            child: Text(label),
          )
        : OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () => setState(() => _done = done),
            child: Text(label),
          );
  }
}
