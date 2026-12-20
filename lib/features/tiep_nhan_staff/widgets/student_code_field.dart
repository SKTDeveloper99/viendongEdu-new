import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../theme/vd_tokens.dart';

/// "Mã của SV": the student shows their own 6-digit code and staff type it.
class StaffStudentCodeField extends StatefulWidget {
  final bool busy;
  final String? error;
  final void Function(String digits) onSubmit;
  const StaffStudentCodeField({
    super.key,
    required this.busy,
    required this.error,
    required this.onSubmit,
  });

  @override
  State<StaffStudentCodeField> createState() => _StaffStudentCodeFieldState();
}

class _StaffStudentCodeFieldState extends State<StaffStudentCodeField> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go() {
    if (_c.text.length == 6 && !widget.busy) widget.onSubmit(_c.text);
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Mã của SV',
          style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
        ),
        const SizedBox(height: 4),
        Text(
          'Sinh viên đưa mã 6 số trên máy của họ? Nhập vào đây.',
          style: TextStyle(color: vd.inkMuted),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _c,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _go(),
                decoration: const InputDecoration(
                  hintText: '6 số',
                  counterText: '',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(72, 52)),
              onPressed: _c.text.length == 6 && !widget.busy ? _go : null,
              child: widget.busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Mở'),
            ),
          ],
        ),
        if (widget.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(widget.error!, style: TextStyle(color: vd.danger)),
          ),
      ],
    );
  }
}
