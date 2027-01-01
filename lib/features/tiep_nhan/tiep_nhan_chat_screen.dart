import 'package:flutter/material.dart';

import '../../components/open_item.dart';
import '../../data/tiep_nhan_repository.dart';
import '../../screens/student_questions_screen.dart';
import '../../theme/vd_tokens.dart';
import '../tiep_nhan_chat/student_ticket_view_model.dart';
import '../tiep_nhan_chat/widgets/blocked_notice.dart';
import '../tiep_nhan_chat/widgets/chat_composer.dart';
import '../tiep_nhan_chat/widgets/live_refresh.dart';
import '../tiep_nhan_chat/widgets/move_sheet.dart';
import '../tiep_nhan_chat/widgets/student_ticket_body.dart';
import 'tiep_nhan_models.dart';
import 'tiep_nhan_ui.dart';

/// A chat v2 ticket for its student.
class TiepNhanChatScreen extends StatefulWidget {
  final TiepNhanTicket ticket;
  final TiepNhanRepository repo;

  /// Right after scanning: the keyboard opens on the message box.
  final bool autofocus;
  const TiepNhanChatScreen({
    super.key,
    required this.ticket,
    this.repo = const TiepNhanRepository(),
    this.autofocus = false,
  });

  @override
  State<TiepNhanChatScreen> createState() => _TiepNhanChatScreenState();
}

class _TiepNhanChatScreenState extends State<TiepNhanChatScreen> {
  late final _vm = StudentTicketViewModel(widget.repo, widget.ticket);

  @override
  void initState() {
    super.initState();
    _vm.refresh();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _move() async {
    String? conversation;
    final moved = await showMoveSheet(
      context,
      ticketId: _vm.ticket.id,
      staffName: _vm.ticket.staffName,
      onMove: (text) async => conversation = await _vm.move(text),
    );
    if (!moved || !mounted) return;
    tiepNhanSnack(context, movedToQuestionsText);
    _openConversation(conversation!, replace: true);
  }

  void _openConversation(String id, {bool replace = false}) {
    final route = MaterialPageRoute<void>(
      builder: (_) => studentThreadScreen(id),
    );
    if (replace) {
      Navigator.pushReplacement(context, route);
    } else {
      Navigator.push(context, route);
    }
  }

  @override
  Widget build(BuildContext context) => OpenItem(kind: OpenKind.studentTicket,
    id: widget.ticket.id,
    onRefresh: _vm.refresh,
    child: _live(),
  );

  Widget _live() => LiveTicketRefresh(
    ticketId: widget.ticket.id,
    onRefresh: _vm.refresh,
    child: ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final t = _vm.ticket;
        final v2 = t.v2;
        final chat = v2?.chat;
        return Scaffold(
          backgroundColor: context.vd.bg,
          appBar: AppBar(
            title: Text(t.staffName),
            actions: [if (v2?.canMove == true) MoveMenu(onMove: _move)],
          ),
          body: Column(
            children: [
              Expanded(
                child: StudentTicketBody(
                  vm: _vm,
                  repo: widget.repo,
                  onMove: _move,
                  onOpenMoved: _openConversation,
                ),
              ),
              if (chat != null && chat.canSend)
                ChatComposer(
                  key: ValueKey('composer-${t.id}'),
                  draftKey: 'tn_chat_${t.id}',
                  hint: 'Viết tin nhắn…',
                  chat: chat,
                  autofocus: widget.autofocus,
                  onSend: _vm.send,
                ),
            ],
          ),
        );
      },
    ),
  );
}
