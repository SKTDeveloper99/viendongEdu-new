import 'package:flutter/material.dart';

import '../../../services/app_session.dart';
import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan_chat/chat_models.dart';
import '../../tiep_nhan_chat/widgets/draft_form.dart';
import '../tiep_nhan_detail_view_model.dart';
import '../tiep_nhan_staff_ui.dart';
import 'people_search.dart';

const _reasonLabel = 'Lý do (ít nhất 10 ký tự)';

/// "Quyền quản trị": only what the server lists in `admin_actions`.
class StaffAdminActions extends StatelessWidget {
  final TiepNhanDetailViewModel vm;
  final TiepNhanV2 v2;
  final String? ownerId;
  const StaffAdminActions({
    super.key,
    required this.vm,
    required this.v2,
    this.ownerId,
  });

  static const _labels = {
    'reassign': 'Giao cho người khác',
    'close': 'Đóng phiếu',
    'reopen': 'Mở lại phiếu',
  };

  Future<void> _open(BuildContext context, String action) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _AdminSheet(vm: vm, action: action, ownerId: ownerId),
    );
    if (done == true && context.mounted) staffSnack(context, 'Đã lưu.');
  }

  @override
  Widget build(BuildContext context) {
    final actions = _labels.keys.where(v2.adminActions.contains).toList();
    if (actions.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.vd.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Quyền quản trị',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: context.vd.ink,
            ),
          ),
          for (final a in actions)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => _open(context, a),
                child: Text(_labels[a]!, textAlign: TextAlign.center),
              ),
            ),
        ],
      ),
    );
  }
}

class _AdminSheet extends StatefulWidget {
  final TiepNhanDetailViewModel vm;
  final String action;
  final String? ownerId;
  const _AdminSheet({
    required this.vm,
    required this.action,
    required this.ownerId,
  });

  @override
  State<_AdminSheet> createState() => _AdminSheetState();
}

class _AdminSheetState extends State<_AdminSheet> {
  String? _toUserId;

  Future<void> _submit(String reason) async {
    final vm = widget.vm;
    final error = await switch (widget.action) {
      'reassign' => vm.reassign(_toUserId!, reason),
      'close' => vm.adminClose(reason),
      _ => vm.adminReopen(reason),
    };
    if (error != null) throw error;
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final label = StaffAdminActions._labels[widget.action]!;
    final reassign = widget.action == 'reassign';
    final me = AppSession.instance.userId;
    final mayTake = me != null && me.isNotEmpty && me != widget.ownerId;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: context.vd.ink,
            ),
          ),
          const SizedBox(height: 12),
          if (reassign && mayTake)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => setState(() => _toUserId = me),
                icon: Icon(
                  _toUserId == me ? Icons.check_circle : Icons.person_outline,
                ),
                label: const Text('Giao cho tôi'),
              ),
            ),
          if (reassign)
            StaffPeopleSearch(
              search: widget.vm.people,
              selected: _toUserId,
              onSelect: (id) => setState(() => _toUserId = id),
            ),
          if (!reassign || _toUserId != null)
            DraftForm(
              draftKey: 'tn_admin_${widget.action}_${widget.vm.id}',
              label: _reasonLabel,
              button: label,
              minChars: 10,
              maxChars: chatMaxChars,
              onSubmit: _submit,
            ),
        ],
      ),
    );
  }
}
