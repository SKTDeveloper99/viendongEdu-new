import 'package:flutter/material.dart';

import '../../../services/offline_snapshot.dart';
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
  State<StaffEditSection> createState() => StaffEditSectionState();
}

class StaffEditSectionState extends State<StaffEditSection> {
  late final _content = TextEditingController(text: widget.ticket.content);
  late String? _category = widget.ticket.category;

  /// Chat v2 keeps unsaved content across leaving the screen.
  String? get _draftKey =>
      widget.ticket.v2 == null ? null : 'tn_content_${widget.ticket.id}';

  @override
  void initState() {
    super.initState();
    if (_draftKey != null) _restore(_draftKey!);
  }

  Future<void> _restore(String key) async {
    final saved = (await OfflineSnapshot.loadDraft(key))?.data;
    if (mounted && saved is String && saved.isNotEmpty) _content.text = saved;
  }

  /// (category, content) when they differ from the saved ticket, else null.
  (String?, String)? get unsaved {
    final content = _content.text.trim();
    return _category == widget.ticket.category &&
            content == (widget.ticket.content ?? '')
        ? null
        : (_category, content);
  }

  /// A refresh moves the fields the person has not touched, never the others.
  @override
  void didUpdateWidget(StaffEditSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final was = oldWidget.ticket.content ?? '';
    final now = widget.ticket.content ?? '';
    if (_category == oldWidget.ticket.category) {
      _category = widget.ticket.category;
    }
    if (was == now) return;
    if (_content.text.trim() == was) _content.text = now;
    // Saved: the draft must not come back over a later change.
    final key = _draftKey;
    if (key != null && _content.text.trim() == now) {
      OfflineSnapshot.saveDraft(key, '');
    }
  }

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
          onChanged: (v) {
            final key = _draftKey;
            if (key == null) return;
            // Equal to what the server has: nothing left to keep.
            OfflineSnapshot.saveDraft(
              key,
              v == (widget.ticket.content ?? '') ? '' : v,
            );
          },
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
