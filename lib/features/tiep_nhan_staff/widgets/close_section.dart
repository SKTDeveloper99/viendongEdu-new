import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../tiep_nhan_staff_models.dart';

/// "Đóng phiếu": a result, a note of at least 30 characters, one button.
class StaffCloseSection extends StatefulWidget {
  final bool busy;
  final void Function(String result, String note) onClose;
  const StaffCloseSection({
    super.key,
    required this.busy,
    required this.onClose,
  });

  @override
  State<StaffCloseSection> createState() => _StaffCloseSectionState();
}

class _StaffCloseSectionState extends State<StaffCloseSection> {
  final _note = TextEditingController();
  String? _result;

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
            'Đóng phiếu',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: vd.ink,
            ),
          ),
          RadioGroup<String>(
            groupValue: _result,
            onChanged: (v) => setState(() => _result = v),
            child: Column(
              children: [
                for (final e in staffCloseResults.entries)
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: e.key,
                    title: Text(e.value),
                  ),
              ],
            ),
          ),
          TextField(
            controller: _note,
            minLines: 3,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Ghi chú đóng phiếu',
              helperText: 'Ít nhất $staffCloseNoteMin ký tự',
              counterText: '$_len/$staffCloseNoteMin',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
            onPressed: _ok ? () => widget.onClose(_result!, _note.text) : null,
            child: const Text('Đóng phiếu'),
          ),
        ],
      ),
    );
  }
}
