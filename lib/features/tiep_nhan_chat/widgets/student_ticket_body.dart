import 'package:flutter/material.dart';

import '../../../data/tiep_nhan_repository.dart';
import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan/tiep_nhan_confirm_block.dart';
import '../../tiep_nhan/tiep_nhan_ui.dart';
import '../chat_models.dart';
import '../student_ticket_view_model.dart';
import 'blocked_notice.dart';
import 'chat_messages.dart';
import 'ticket_header.dart';
import 'verdict_panel.dart';

/// Everything above the message box.
class StudentTicketBody extends StatefulWidget {
  final StudentTicketViewModel vm;
  final TiepNhanRepository repo;
  final VoidCallback onMove;
  final void Function(String conversationId) onOpenMoved;
  const StudentTicketBody({
    super.key,
    required this.vm,
    required this.repo,
    required this.onMove,
    required this.onOpenMoved,
  });

  @override
  State<StudentTicketBody> createState() => _StudentTicketBodyState();
}

class _StudentTicketBodyState extends State<StudentTicketBody> {
  final _scroll = ScrollController();
  int _seen = 0;

  /// While the student is asked "đã xong chưa?" the talk is folded away.
  bool _showTalk = false;

  void _followNewMessages(bool follow) {
    final n = widget.vm.messages.length;
    if (n == _seen) return;
    _seen = n;
    if (!follow) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final t = vm.ticket;
    final v2 = t.v2;
    if (v2 == null) {
      return TiepNhanMessage(tiepNhanUpdating, onRetry: vm.refresh);
    }
    final chat = v2.chat;
    final waiting = v2.isWaiting;
    _followNewMessages(!waiting);
    return RefreshIndicator(
      onRefresh: vm.refresh,
      child: SingleChildScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (vm.error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  tiepNhanErrorText(vm.error!),
                  style: TextStyle(color: context.vd.danger),
                ),
              ),
            TicketHeader(t),
            if (t.needsConfirmation)
              TiepNhanConfirmBlock(
                ticket: t,
                repo: widget.repo,
                onDone: vm.refresh,
              ),
            if (!vm.loaded && vm.error == null)
              const Center(child: CircularProgressIndicator()),
            if (chat != null && vm.loaded) ..._talk(chat, waiting),
            ChatBlockedNotice(
              v2: v2,
              onMove: widget.onMove,
              onOpenMoved: v2.movedConversationId == null
                  ? null
                  : () => widget.onOpenMoved(v2.movedConversationId!),
            ),
            VerdictPanel(
              key: ValueKey('verdict-${v2.phase}'),
              ticket: t,
              repo: widget.repo,
              onNotDone: vm.notDone,
              onDone: vm.refresh,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _talk(TiepNhanChatInfo chat, bool waiting) {
    final vm = widget.vm;
    final messages = ChatMessages(metAt: vm.ticket.when, messages: vm.messages);
    if (vm.messages.isEmpty) {
      return [
        messages,
        if (chat.canSend)
          TicketFirstPrompt(
            askCategory: vm.ticket.category == null && vm.ticket.v2!.isOpen,
            onCategory: vm.topic,
          ),
      ];
    }
    if (!waiting) return [messages];
    return [
      Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: ListTile(
          leading: const Icon(Icons.chat_bubble_outline),
          title: Text('Cuộc trao đổi · ${vm.messages.length} tin nhắn'),
          trailing: Icon(_showTalk ? Icons.expand_less : Icons.expand_more),
          onTap: () => setState(() => _showTalk = !_showTalk),
        ),
      ),
      if (_showTalk) messages,
    ];
  }
}
