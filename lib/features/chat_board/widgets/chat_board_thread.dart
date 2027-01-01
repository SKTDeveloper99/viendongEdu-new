import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan_chat/chat_models.dart';
import '../../tiep_nhan_chat/widgets/chat_messages.dart';
import '../chat_board_thread_view_model.dart';

/// The messages and the "Chỉ xem" line. No composer, ever.
class ChatBoardThread extends StatelessWidget {
  final ChatBoardThreadViewModel vm;
  const ChatBoardThread({super.key, required this.vm});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final d = vm.detail;
    if (d == null) {
      final text = vm.gone ?? vm.error;
      if (text == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: vm.load, child: const Text('Thử lại')),
            ],
          ),
        ),
      );
    }
    final c = d.conversation;
    return RefreshIndicator(
      onRefresh: vm.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          if (c.subject.isNotEmpty)
            Text(
              c.subject,
              style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
            ),
          Text(
            [
              c.targetLabel,
              if (c.responsibleName.isNotEmpty)
                'Phụ trách: ${c.responsibleName}',
            ].where((s) => s.isNotEmpty).join(' · '),
            style: TextStyle(color: vd.inkMuted),
          ),
          Text('Chỉ xem', style: TextStyle(color: vd.inkMuted)),
          if (vm.error != null)
            Text(
              'Chưa tải lại được: ${vm.error}',
              style: TextStyle(color: vd.danger),
            ),
          const SizedBox(height: 12),
          if (d.messages.isEmpty)
            Text('Chưa có tin nhắn.', style: TextStyle(color: vd.inkMuted))
          else
            ChatMessages(
              metAt: null,
              showMet: false,
              messages: [
                for (final m in d.messages)
                  ChatMessage(
                    id: m.id,
                    fromStudent: m.fromStudent,
                    name: m.fromStudent ? c.studentName : m.actorName,
                    body: m.body,
                    at: m.at,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
