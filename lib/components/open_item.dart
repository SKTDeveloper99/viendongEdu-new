import 'package:flutter/material.dart';

import '../services/tiep_nhan_push.dart';

/// What a screen shows. Ids of different kinds never match each other.
enum OpenKind {
  studentTicket(_ticketText),
  staffTicket(_ticketText),
  conversation('Cuộc trao đổi này đã mở. Bấm quay lại để xem.'),

  /// The Hỏi nhà trường list; registered with an empty id.
  conversationList(''),
  supportRequest('Yêu cầu này đã mở. Bấm quay lại để xem.'),
  chatBoard('Cuộc trao đổi này đã mở. Bấm quay lại để xem.');

  static const _ticketText = 'Phiếu này đã mở. Bấm quay lại để xem.';

  final String alreadyOpenText;
  const OpenKind(this.alreadyOpenText);
}

/// Marks a screen as open while it is in the tree, so that tapping a
/// notification for the same thing refreshes it instead of opening it twice.
class OpenItem extends StatefulWidget {
  final OpenKind kind;
  final String id;
  final Future<void> Function() onRefresh;

  /// The conversation list only: opens a conversation on top of itself.
  final void Function(String id)? onShow;
  final Widget child;
  const OpenItem({
    super.key,
    required this.kind,
    this.id = '',
    required this.onRefresh,
    this.onShow,
    required this.child,
  });

  static final _open = <_OpenItemState>[];

  /// True when [route], which a push points at, is already served by an open
  /// screen and nothing must be pushed. A covered screen stays covered
  /// (popping could throw away typed text); the person is told to go back.
  static bool refreshInstead(
    String route, [
    Map<String, dynamic> data = const {},
  ]) {
    String? after(String prefix) =>
        route.startsWith(prefix) ? route.substring(prefix.length) : null;
    OpenKind kind = OpenKind.conversation;
    var id = after('/student_questions/');
    if (id == null && route != '/student_questions') {
      if (route == '/tiep_nhan_staff/phieu') {
        kind = OpenKind.staffTicket;
        id = tiepNhanPushId(data);
      } else if ((id = after('/tiep_nhan/')) != null) {
        kind = OpenKind.studentTicket;
      } else if ((id = after('/student_support/')) != null) {
        kind = OpenKind.supportRequest;
      } else if ((id = after('/chat_board/')) != null) {
        kind = OpenKind.chatBoard;
      }
      if (id == null) return false;
    }
    final open = id == null ? null : _find(kind, id);
    if (open != null) {
      open.widget.onRefresh();
      if (!open._route!.isCurrent) {
        ScaffoldMessenger.maybeOf(
          open.context,
        )?.showSnackBar(SnackBar(content: Text(kind.alreadyOpenText)));
      }
      return true;
    }
    // The list on top needs no second copy of itself under the conversation.
    if (kind != OpenKind.conversation) return false;
    final list = _find(OpenKind.conversationList, '');
    if (list == null || !list._route!.isCurrent) return false;
    id == null ? list.widget.onRefresh() : list.widget.onShow!(id);
    return true;
  }

  static _OpenItemState? _find(OpenKind kind, String id) => _open.reversed
      .where(
        (s) =>
            s.widget.kind == kind &&
            s.widget.id == id &&
            (s._route?.isActive ?? false),
      )
      .firstOrNull;

  @override
  State<OpenItem> createState() => _OpenItemState();
}

class _OpenItemState extends State<OpenItem> {
  ModalRoute<dynamic>? _route;

  @override
  void initState() {
    super.initState();
    OpenItem._open.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    OpenItem._open.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
