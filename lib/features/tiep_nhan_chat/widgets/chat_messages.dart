import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan/tiep_nhan_ui.dart';
import '../chat_models.dart';

/// The line saying how the meeting happened, then the messages.
class ChatMessages extends StatelessWidget {
  final DateTime? metAt;
  final List<ChatMessage> messages;

  /// False for a conversation that did not start from a meeting.
  final bool showMet;
  const ChatMessages({
    super.key,
    required this.metAt,
    required this.messages,
    this.showMet = true,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (showMet)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'Quét mã gặp nhau lúc ${tiepNhanTime(metAt)}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: context.vd.success,
            ),
          ),
        ),
      for (final m in messages) _Bubble(m),
    ],
  );
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  const _Bubble(this.message);

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final m = message;
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.88,
        child: Align(
          alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: m.mine ? vd.accentSoft : vd.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    m.mine ? 'Bạn' : m.name,
                    if (m.kind == 'not_done_reason') 'Chưa xong',
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: vd.ink,
                  ),
                ),
                Text(m.body, style: TextStyle(color: vd.ink)),
                Text(
                  tiepNhanTime(m.at),
                  style: TextStyle(fontSize: 11, color: vd.inkMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
