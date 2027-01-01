import 'package:flutter/material.dart';

import '../../components/open_item.dart';
import '../../data/student_support_repository.dart';
import '../../services/crm_session_guard.dart';
import '../../theme/vd_tokens.dart';
import '../tiep_nhan_chat/chat_models.dart';
import '../tiep_nhan_chat/widgets/chat_composer.dart';
import '../tiep_nhan_chat/widgets/live_refresh.dart';
import 'support_request_view_model.dart';
import 'widgets/support_thread.dart';

/// A student support request: the conversation, and a reply for its owner.
/// Needs only the request id (bell, list, push).
class SupportRequestScreen extends StatefulWidget {
  final String requestId;
  final StudentSupportRepository repository;
  const SupportRequestScreen({
    super.key,
    required this.requestId,
    this.repository = const StudentSupportRepository(),
  });

  @override
  State<SupportRequestScreen> createState() => _SupportRequestScreenState();
}

class _SupportRequestScreenState extends State<SupportRequestScreen> {
  late final _vm = SupportRequestViewModel(widget.repository, widget.requestId)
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

  @override
  Widget build(BuildContext context) => OpenItem(
    kind: OpenKind.supportRequest,
    id: widget.requestId,
    onRefresh: _vm.load,
    child: _live(),
  );

  Widget _live() => LiveTicketRefresh(
    ticketId: 'support:${widget.requestId}',
    onRefresh: _vm.load,
    child: ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final d = _vm.detail;
        final r = d?.request;
        return Scaffold(
          backgroundColor: context.vd.bg,
          appBar: AppBar(
            title: Text(
              r == null || r.studentName.isEmpty
                  ? 'Hỏi nhà trường'
                  : '${r.studentName} · ${r.studentMssv}',
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                tooltip: 'Tải lại',
                onPressed: _vm.load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: SupportThread(
                  detail: d,
                  error: _vm.error,
                  onRefresh: _vm.load,
                ),
              ),
              if (d != null && d.canReply)
                ChatComposer(
                  draftKey: 'support_reply:${widget.requestId}',
                  hint: 'Trả lời sinh viên',
                  chat: const TiepNhanChatInfo(canSend: true, maxChars: 4000),
                  onSend: (body, _) => _vm.send(body),
                ),
            ],
          ),
        );
      },
    ),
  );
}
