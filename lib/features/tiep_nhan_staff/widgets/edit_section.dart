import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../tiep_nhan_staff_models.dart';

/// Category chips and the content field with "Lưu".
class StaffEditSection extends StatefulWidget {
  final StaffTicket ticket;
  final bool busy;
  final void Function(String? category, String content) onSave;
  const StaffEditSection({
    super.key,
    required this.ticket,
    required this.busy,
    required this.onSave,
  });

  @override
  State<StaffEditSection> createState() => _StaffEditSectionState();
}

class _StaffEditSectionState extends State<StaffEditSection> {
  late final _content = TextEditingController(text: widget.ticket.content);
  late String? _category = widget.ticket.category;

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Việc gì?',
          style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final e in staffCategoryLabels.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: _category == e.key,
                onSelected: (_) => setState(() => _category = e.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _content,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: 'Nội dung',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
          onPressed: widget.busy
              ? null
              : () => widget.onSave(_category, _content.text.trim()),
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
