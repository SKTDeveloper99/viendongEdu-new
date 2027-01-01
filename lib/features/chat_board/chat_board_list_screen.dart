import 'package:flutter/material.dart';

import '../../data/chat_board_repository.dart';
import '../../services/crm_session_guard.dart';
import '../../theme/vd_tokens.dart';
import 'chat_board_list_view_model.dart';
import 'chat_board_thread_screen.dart';
import 'widgets/chat_board_filters.dart';
import 'widgets/chat_board_results.dart';

/// "Trao đổi của sinh viên": every conversation for an admin, the shared ones
/// for anyone else.
class ChatBoardListScreen extends StatefulWidget {
  final ChatBoardRepository repository;
  const ChatBoardListScreen({
    super.key,
    this.repository = const ChatBoardRepository(),
  });

  @override
  State<ChatBoardListScreen> createState() => _ChatBoardListScreenState();
}

class _ChatBoardListScreenState extends State<ChatBoardListScreen> {
  late final _vm = ChatBoardListViewModel(widget.repository)
    ..addListener(_onChanged);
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

  Future<void> _open(String id) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChatBoardThreadScreen(
          conversationId: id,
          repository: widget.repository,
        ),
      ),
    );
    if (mounted) _vm.load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.vd.bg,
    appBar: AppBar(title: const Text('Trao đổi của sinh viên')),
    body: ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => Column(
        children: [
          ChatBoardFilters(
            target: _vm.target,
            onSearch: _vm.search,
            onTarget: _vm.setTarget,
          ),
          Expanded(
            child: ChatBoardResults(vm: _vm, onOpen: _open),
          ),
        ],
      ),
    ),
  );
}
