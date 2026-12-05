import 'package:flutter/material.dart';

import '../../services/crm_api_service.dart';
import '../../services/crm_session_guard.dart';
import '../../theme/vd_tokens.dart';
import 'piece_giver_api.dart';

/// Lời khen offered right after Duyệt on one person (the web's `tpPraise*`,
/// public/js/pages/teacherProgress/detail-review.js). Never blocks anything:
/// "Bỏ qua" closes it, a refusal shows the server's sentence and keeps the
/// text. The praise lands in Bình luận for everyone on the task.
class PiecePraiseCard extends StatefulWidget {
  final String taskId;
  final String assignmentId;
  final String name;

  /// People on the task who are not cancelled; more than one adds the choice.
  final int count;

  /// Called with true after a successful send, false after "Bỏ qua".
  final void Function(bool sent) onClose;

  const PiecePraiseCard({
    super.key,
    required this.taskId,
    required this.assignmentId,
    required this.name,
    required this.count,
    required this.onClose,
  });

  @override
  State<PiecePraiseCard> createState() => _PiecePraiseCardState();
}

class _PiecePraiseCardState extends State<PiecePraiseCard> {
  static const _all = 'Cảm ơn mọi người, làm tốt lắm!';
  late final String _one = 'Cảm ơn ${widget.name}, làm tốt lắm!';
  late final TextEditingController _ctrl = TextEditingController(text: _one);
  bool _everyone = false;
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  // An untouched sentence follows the choice; an edited one is kept.
  void _choose(bool everyone) {
    setState(() {
      _everyone = everyone;
      _err = null;
      if (_ctrl.text == _one || _ctrl.text == _all) {
        _ctrl.text = everyone ? _all : _one;
      }
    });
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      setState(() => _err = 'Viết một câu trước khi gửi.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await PieceGiverApi.praise(
        widget.taskId,
        text,
        assignmentId: _everyone && widget.count > 1
            ? null
            : widget.assignmentId,
      );
      if (mounted) widget.onClose(true);
    } on EmsException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        handleCrmAuthError(context, e);
        return;
      }
      setState(() {
        _busy = false;
        _err = e.message;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _err = 'Mất kết nối, chưa gửi được. Bấm gửi lại.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final everyone = _everyone && widget.count > 1;
    return Container(
      key: const ValueKey('praise-card'),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: vd.successSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Đã duyệt ${widget.name}. Gửi lời khen?',
            style: TextStyle(fontWeight: FontWeight.w600, color: vd.ink),
          ),
          if (widget.count > 1) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text('Chỉ ${widget.name}'),
                  selected: !everyone,
                  onSelected: (_) => _choose(false),
                ),
                ChoiceChip(
                  label: Text('Cả ${widget.count} người trong việc'),
                  selected: everyone,
                  onSelected: (_) => _choose(true),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('praise-text'),
            controller: _ctrl,
            minLines: 1,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
              helperText: 'Hiện trong Bình luận, mọi người trong việc đều thấy',
            ),
          ),
          if (_err != null)
            Text(_err!, style: TextStyle(color: vd.danger, fontSize: 13)),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _busy ? null : () => widget.onClose(false),
                child: const Text('Bỏ qua'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : _send,
                child: Text(
                  _busy
                      ? 'Đang gửi…'
                      : (everyone
                            ? 'Khen cả ${widget.count} người'
                            : 'Khen ${widget.name}'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
