import 'package:flutter/material.dart';

import '../../../models/chat_board.dart';
import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan/tiep_nhan_ui.dart';

class ChatBoardRowCard extends StatelessWidget {
  final ChatBoardRow row;
  final bool showViewers;
  final VoidCallback onTap;
  const ChatBoardRowCard({
    super.key,
    required this.row,
    required this.showViewers,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final muted = TextStyle(fontSize: 12, color: vd.inkMuted);
    final meta = [
      row.targetLabel,
      row.responsibleName.isEmpty
          ? 'Chưa có người phụ trách'
          : 'Phụ trách: ${row.responsibleName}',
    ].where((s) => s.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: vd.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${row.studentName} · ${row.studentMssv}',
                  style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
                ),
                if (row.subject.isNotEmpty)
                  Text(row.subject, style: TextStyle(color: vd.ink)),
                if (row.lastMessagePreview.isNotEmpty)
                  Text(
                    row.lastMessagePreview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: vd.inkMuted),
                  ),
                const SizedBox(height: 4),
                Text(meta, style: muted),
                Text(
                  [
                    tiepNhanTime(row.lastMessageAt),
                    if (showViewers && row.viewerCount != null)
                      '${row.viewerCount} người được xem',
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
