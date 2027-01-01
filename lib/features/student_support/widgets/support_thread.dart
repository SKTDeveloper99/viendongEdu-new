import 'package:flutter/material.dart';

import '../../../models/support_request.dart';
import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan_chat/chat_models.dart';
import '../../tiep_nhan_chat/widgets/chat_messages.dart';

/// Title, state and messages; loading and error before the first answer.
class SupportThread extends StatelessWidget {
  final SupportDetail? detail;
  final String? error;
  final Future<void> Function() onRefresh;
  const SupportThread({
    super.key,
    required this.detail,
    required this.error,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final d = detail;
    if (d == null) {
      if (error == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onRefresh,
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }
    final r = d.request;
    final messages = [
      for (final m in d.messages)
        ChatMessage(
          id: m.id,
          fromStudent: m.fromStudent,
          name: m.fromStudent ? r.studentName : m.actorName,
          body: m.body,
          at: m.at,
          mine: d.isOwner && !m.fromStudent && m.actorName == r.ownerName,
        ),
    ];
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            r.title,
            style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
          ),
          Text(r.stateLabel, style: TextStyle(color: vd.inkMuted)),
          if (error != null)
            Text(
              'Chưa tải lại được: $error',
              style: TextStyle(color: vd.danger),
            ),
          const SizedBox(height: 12),
          if (messages.isEmpty)
            Text(r.submission, style: TextStyle(color: vd.ink))
          else
            ChatMessages(metAt: null, showMet: false, messages: messages),
          if (!d.canReply)
            Text(
              r.isSatisfied
                  ? 'Yêu cầu đã được giải quyết.'
                  : 'Chỉ người phụ trách trả lời sinh viên.',
              textAlign: TextAlign.center,
              style: TextStyle(color: vd.inkMuted),
            ),
        ],
      ),
    );
  }
}
