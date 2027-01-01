import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan/tiep_nhan_ui.dart';
import '../../tiep_nhan_chat/widgets/blocked_notice.dart';
import '../../tiep_nhan_chat/widgets/chat_composer.dart';
import '../../tiep_nhan_chat/widgets/chat_messages.dart';
import '../../tiep_nhan_chat/widgets/live_refresh.dart';
import '../../tiep_nhan_chat/widgets/move_sheet.dart';
import '../tiep_nhan_detail_view_model.dart';
import '../tiep_nhan_staff_models.dart';

/// A chat v2 ticket for staff: "Trao đổi" and "Xử lý phiếu". A ticket without
/// a chat (entered by hand) has only the second part.
class StaffChatDetail extends StatelessWidget {
  final TiepNhanDetailViewModel vm;
  final StaffTicketDetail detail;
  final Widget processing;
  const StaffChatDetail({
    super.key,
    required this.vm,
    required this.detail,
    required this.processing,
  });

  Future<void> _move(BuildContext context) async {
    final t = detail.ticket;
    final moved = await showMoveSheet(
      context,
      ticketId: t.id,
      staffName: t.staffName,
      onMove: (text) async {
        final error = await vm.move(text);
        if (error != null) throw error;
      },
    );
    if (moved && context.mounted) {
      tiepNhanSnack(context, movedToQuestionsText);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = detail.ticket;
    final v2 = t.v2!;
    final hasChat = v2.chat != null;
    final vd = context.vd;
    return LiveTicketRefresh(
      ticketId: t.id,
      onRefresh: vm.load,
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: vd.bg,
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.studentName, overflow: TextOverflow.ellipsis),
                Text(
                  [
                    t.mssv,
                    t.classCode,
                    t.ticketNo,
                  ].where((s) => s.isNotEmpty).join(' · '),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: vd.onHeader),
                ),
              ],
            ),
            actions: [
              if (v2.canMove || v2.adminActions.contains('move'))
                MoveMenu(onMove: () => _move(context)),
            ],
            bottom: hasChat
                ? TabBar(
                    labelColor: vd.onHeader,
                    unselectedLabelColor: vd.onHeader.withValues(alpha: 0.85),
                    indicatorColor: vd.onHeader,
                    tabs: const [
                      Tab(text: 'Trao đổi'),
                      Tab(text: 'Xử lý phiếu'),
                    ],
                  )
                : null,
          ),
          body: !hasChat
              ? processing
              : Builder(
                  builder: (context) {
                    final tabs = DefaultTabController.of(context);
                    // Both parts stay alive, so typed text survives a switch.
                    return ListenableBuilder(
                      listenable: tabs,
                      builder: (context, _) => IndexedStack(
                        index: tabs.index,
                        children: [_talk(context), processing],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _talk(BuildContext context) {
    final t = detail.ticket;
    final v2 = t.v2!;
    final chat = v2.chat!;
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: vm.load,
            child: SingleChildScrollView(
              reverse: detail.messages.isNotEmpty,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (vm.error != null)
                    Text(vm.error!, style: TextStyle(color: context.vd.danger)),
                  ChatMessages(metAt: t.when, messages: detail.messages),
                  ChatBlockedNotice(
                    v2: v2,
                    staff: true,
                    onMove: () => _move(context),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (chat.canSend)
          ChatComposer(
            key: ValueKey('composer-${t.id}'),
            draftKey: 'tn_chat_${t.id}',
            hint: 'Nhắn cho sinh viên…',
            chat: chat,
            onSend: (body, clientId) async {
              try {
                await vm.send(body, clientId);
              } catch (_) {
                vm.load();
                rethrow;
              }
            },
          ),
      ],
    );
  }
}
