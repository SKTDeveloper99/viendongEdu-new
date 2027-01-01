import 'package:flutter/material.dart';

import '../../../services/offline_snapshot.dart';
import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan_chat/widgets/blocked_notice.dart';
import '../tiep_nhan_staff_models.dart';

/// "Đóng phiếu": a result, a note of at least 30 characters, one button.
class StaffCloseSection extends StatefulWidget {
  final bool busy;
  final void Function(String result, String note) onClose;

  /// Set for chat v2: "báo đã xong" wording, no 'referred' result, and the
  /// note is kept as a draft under this key.
  final String? draftKey;
  const StaffCloseSection({
    super.key,
    required this.busy,
    required this.onClose,
    this.draftKey,
  });

  @override
  State<StaffCloseSection> createState() => _StaffCloseSectionState();
}

class _StaffCloseSectionState extends State<StaffCloseSection> {
  final _note = TextEditingController();
  String? _result;

  bool get _v2 => widget.draftKey != null;

  @override
  void initState() {
    super.initState();
    if (_v2) _restore();
  }

  Future<void> _restore() async {
    final data = (await OfflineSnapshot.loadDraft(widget.draftKey!))?.data;
    if (data is! Map || !mounted || _note.text.isNotEmpty) return;
    setState(() {
      _note.text = data['note']?.toString() ?? '';
      _result ??= data['result']?.toString();
    });
  }

  void _keep() {
    if (!_v2) return;
    OfflineSnapshot.saveDraft(widget.draftKey!, {
      'note': _note.text,
      'result': ?_result,
    });
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  int get _len => _note.text.trim().length;
  bool get _ok => _result != null && _len >= staffCloseNoteMin && !widget.busy;

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: vd.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: vd.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _v2 ? 'Kết quả' : 'Đóng phiếu',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: vd.ink,
            ),
          ),
          // The tiles need a Material above the coloured box for their ink.
          Material(
            type: MaterialType.transparency,
            child: RadioGroup<String>(
            groupValue: _result,
            onChanged: (v) {
              setState(() => _result = v);
              _keep();
            },
            child: Column(
              children: [
                for (final e in staffCloseResults.entries.where(
                  (e) => !_v2 || e.key != 'referred',
                ))
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: e.key,
                    title: Text(e.value),
                  ),
              ],
            ),
          ),
          ),
          TextField(
            controller: _note,
            minLines: 3,
            maxLines: 6,
            onChanged: (_) {
              setState(() {});
              _keep();
            },
            decoration: InputDecoration(
              labelText: _v2 ? 'Ghi chú đã làm gì' : 'Ghi chú đóng phiếu',
              helperText: 'Ít nhất $staffCloseNoteMin ký tự',
              counterText: '$_len/$staffCloseNoteMin',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
            onPressed: _ok ? () => widget.onClose(_result!, _note.text) : null,
            child: Text(
              _v2 ? 'Báo đã xong, chờ SV xác nhận' : 'Đóng phiếu',
              textAlign: TextAlign.center,
            ),
          ),
          if (_v2)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                staffKeepsTicketText,
                style: TextStyle(fontSize: 13, color: vd.inkMuted),
              ),
            ),
        ],
      ),
    );
  }
}
