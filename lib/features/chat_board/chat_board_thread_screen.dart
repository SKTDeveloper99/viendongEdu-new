import 'package:flutter/material.dart';

import '../../components/open_item.dart';
import '../../data/chat_board_repository.dart';
import '../../services/crm_session_guard.dart';
import '../../theme/vd_tokens.dart';
import '../tiep_nhan_chat/widgets/live_refresh.dart';
import 'chat_board_thread_view_model.dart';
import 'widgets/chat_board_thread.dart';
import 'widgets/viewers_sheet.dart';

/// One conversation, read only. Needs only its id (list, bell, push).
class ChatBoardThreadScreen extends StatefulWidget {
  final String conversationId;
  final ChatBoardRepository repository;
  const ChatBoardThreadScreen({
    super.key,
    required this.conversationId,
    this.repository = const ChatBoardRepository(),
  });

  @override
  State<ChatBoardThreadScreen> createState() => _ChatBoardThreadScreenState();
}

class _ChatBoardThreadScreenState extends State<ChatBoardThreadScreen> {
  late final _vm = ChatBoardThreadViewModel(
    widget.repository,
    widget.conversationId,
  )..addListener(_onChanged);
  bool _authHandled = false;

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.removeListener(_onChanged);
    _vm.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (_vm.authError == null || _authHandled || !mounted) return;
    _authHandled = true;
    handleCrmAuthError(context, _vm.authError!);
  }

  @override
  Widget build(BuildContext context) => OpenItem(
    kind: OpenKind.chatBoard,
    id: widget.conversationId,
    onRefresh: _vm.load,
    child: LiveTicketRefresh(
      ticketId: 'chat_board:${widget.conversationId}',
      onRefresh: _vm.load,
      child: ListenableBuilder(listenable: _vm, builder: _page),
    ),
  );

  Widget _page(BuildContext context, Widget? _) {
    final d = _vm.detail;
    final c = d?.conversation;
    return Scaffold(
      backgroundColor: context.vd.bg,
      appBar: AppBar(
        title: Text(
          c == null ? 'Trao đổi' : '${c.studentName} · ${c.studentMssv}',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (d != null && d.canShare)
            IconButton(
              tooltip: 'Ai được xem',
              onPressed: () => showViewersSheet(context, _vm),
              icon: const Icon(Icons.group_outlined),
            ),
          IconButton(
            tooltip: 'Tải lại',
            onPressed: _vm.load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(top: false, child: ChatBoardThread(vm: _vm)),
    );
  }
}
