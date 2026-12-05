import 'package:flutter/material.dart';

import '../../theme/vd_tokens.dart';
import '../nhom/small_group_screens.dart' show PeoplePicker;

/// Server limit (MAX_TASK_PARTNERS in the CRM's lib/tasks).
const maxPartners = 20;

/// "Người phối hợp (không bắt buộc)": people who follow a piece of work and
/// hear about it, with no part of their own to hand in. Picked with the same
/// directory picker as the receivers; anyone already doing the work is not
/// offered (the picker's `exclude`), and the line below says why.
class PartnerField extends StatelessWidget {
  /// Chosen partners: user id to name.
  final Map<String, String> partners;

  /// People doing the work: they cannot also be partners.
  final Set<String> receivers;
  final bool enabled;
  final ValueChanged<Map<String, String>> onChanged;
  const PartnerField({
    super.key,
    required this.partners,
    required this.receivers,
    required this.onChanged,
    this.enabled = true,
  });

  Future<void> _pick(BuildContext context) async {
    final r = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => PeoplePicker(
          title: 'Người phối hợp',
          max: maxPartners - partners.length,
          exclude: {...receivers, ...partners.keys},
        ),
      ),
    );
    if (r != null) onChanged({...partners, ...r});
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final n = partners.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          key: const ValueKey('give-partners'),
          onPressed: enabled ? () => _pick(context) : null,
          icon: const Icon(Icons.group_add_outlined),
          label: Text(
            n == 0 ? 'Người phối hợp (không bắt buộc)' : 'Người phối hợp ($n)',
          ),
        ),
        if (n > 0)
          Wrap(
            spacing: 6,
            children: [
              for (final e in partners.entries)
                InputChip(
                  key: ValueKey('partner-${e.key}'),
                  label: Text(e.value),
                  onDeleted: enabled
                      ? () => onChanged({...partners}..remove(e.key))
                      : null,
                ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Người đã nhận việc không thể phối hợp, và ngược lại.',
            style: TextStyle(color: vd.inkMuted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

/// "Bỏ việc đang soạn?": true = leave ("Tiếp tục soạn" is the default).
Future<bool> askDropDraft(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bỏ việc đang soạn?'),
        actions: [
          for (final (t, v) in [('Bỏ', true), ('Tiếp tục soạn', false)])
            TextButton(
              autofocus: !v,
              onPressed: () => Navigator.pop(c, v),
              child: Text(t),
            ),
        ],
      ),
    ) ??
    false;
