import 'package:flutter/material.dart';

import '../../services/crm_api_service.dart' show EmsException;
import '../../services/crm_session_guard.dart';
import '../../theme/vd_tokens.dart';
import 'piece_giver_api.dart';

/// "Huỷ việc": the reason, then `POST /v1/tasks/:id/cancel`. It stays open
/// with the typed reason when the server refuses. Answers true when the piece
/// was cancelled, false after a failed try, null when left untouched.
class PieceCancelDialog extends StatefulWidget {
  final String taskId;
  const PieceCancelDialog({super.key, required this.taskId});

  static Future<bool?> show(BuildContext context, String taskId) =>
      showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PieceCancelDialog(taskId: taskId),
      );

  @override
  State<PieceCancelDialog> createState() => _PieceCancelDialogState();
}

class _PieceCancelDialogState extends State<PieceCancelDialog> {
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final note = _note.text.trim();
    if (_busy || note.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await PieceGiverApi.cancel(widget.taskId, note);
      if (mounted) Navigator.pop(context, true);
    } on EmsException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        handleCrmAuthError(context, e);
        return;
      }
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Không huỷ được việc. Thử lại sau.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Huỷ việc'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Việc sẽ bị huỷ cho tất cả người thực hiện. '
              'Lịch sử vẫn được giữ lại.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('cancel-note'),
              controller: _note,
              enabled: !_busy,
              autofocus: true,
              minLines: 3,
              maxLines: 5,
              maxLength: 1000,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Lý do huỷ việc',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: vd.danger)),
          ],
        ),
        actions: [
          TextButton(
            key: const ValueKey('cancel-back'),
            onPressed: _busy
                ? null
                : () => Navigator.pop(context, _error == null ? null : false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const ValueKey('cancel-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: vd.danger,
              foregroundColor: vd.onPrimary,
            ),
            onPressed: _busy || _note.text.trim().isEmpty ? null : _send,
            child: Text(_busy ? 'Đang huỷ…' : 'Huỷ việc'),
          ),
        ],
      ),
    );
  }
}
