import 'package:flutter/material.dart';

import '../../../services/offline_snapshot.dart';
import '../../../theme/vd_tokens.dart';
import '../tiep_nhan_detail_view_model.dart';

/// The ticket now belongs to someone else. What was typed and not sent is
/// shown so that it can still be copied.
class StaffTicketGone extends StatefulWidget {
  final String ticketId;
  const StaffTicketGone({super.key, required this.ticketId});

  @override
  State<StaffTicketGone> createState() => _StaffTicketGoneState();
}

class _StaffTicketGoneState extends State<StaffTicketGone> {
  late final Future<String> _draft = _load();

  Future<String> _load() async {
    final value = await OfflineSnapshot.loadDraft('tn_chat_${widget.ticketId}');
    final data = value?.data;
    return data is Map ? data['text']?.toString() ?? '' : '';
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Scaffold(
      backgroundColor: vd.bg,
      appBar: AppBar(title: const Text('Phiếu tiếp nhận')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            ticketGivenAwayText,
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
          ),
          FutureBuilder<String>(
            future: _draft,
            builder: (context, snap) {
              final text = snap.data ?? '';
              if (text.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Tin nhắn chưa gửi của bạn:',
                      style: TextStyle(color: vd.inkMuted),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(text, style: TextStyle(color: vd.ink)),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
