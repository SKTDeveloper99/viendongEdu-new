import 'package:flutter/material.dart';

import '../../../models/chat_board.dart';
import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan/tiep_nhan_ui.dart';
import '../chat_board_thread_view_model.dart';

/// The current viewers, each removable after a confirmation.
class ViewerList extends StatefulWidget {
  final List<ChatBoardViewer> viewers;
  final ChatBoardThreadViewModel vm;
  const ViewerList({super.key, required this.viewers, required this.vm});

  @override
  State<ViewerList> createState() => _ViewerListState();
}

class _ViewerListState extends State<ViewerList> {
  String? _error;

  Future<void> _remove(ChatBoardViewer v) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bỏ quyền xem'),
        content: Text('${v.fullName} sẽ không xem được cuộc trao đổi này nữa.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Bỏ quyền xem'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _error = null);
    final error = await widget.vm.unshare(v.userId);
    if (mounted) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Ai được xem',
          style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
        ),
        if (_error != null) Text(_error!, style: TextStyle(color: vd.danger)),
        if (widget.viewers.isEmpty)
          Text('Chưa chia sẻ cho ai.', style: TextStyle(color: vd.inkMuted)),
        for (final v in widget.viewers)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    v.fullName,
                    v.roleLabel,
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: TextStyle(fontWeight: FontWeight.w600, color: vd.ink),
                ),
                Text('Lý do: ${v.reason}', style: TextStyle(color: vd.ink)),
                Text(
                  [
                    if (v.grantedByName.isNotEmpty)
                      'Chia sẻ bởi ${v.grantedByName}',
                    tiepNhanTime(v.grantedAt),
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: TextStyle(fontSize: 12, color: vd.inkMuted),
                ),
                TextButton(
                  onPressed: widget.vm.busy ? null : () => _remove(v),
                  child: const Text('Bỏ quyền xem'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
