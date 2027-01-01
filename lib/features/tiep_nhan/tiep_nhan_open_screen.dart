import 'package:flutter/material.dart';

import '../../components/open_item.dart';
import '../../data/tiep_nhan_repository.dart';
import 'tiep_nhan_chat_screen.dart';
import 'tiep_nhan_detail_screen.dart';
import 'tiep_nhan_list_screen.dart';
import 'tiep_nhan_models.dart';

/// The screen of one ticket: chat v2 when the server marks it so, otherwise
/// the screen from before.
Widget tiepNhanTicketScreen(
  TiepNhanTicket ticket,
  TiepNhanRepository repo, {
  bool autofocus = false,
}) => ticket.v2 == null
    ? TiepNhanDetailScreen(ticket: ticket, repo: repo)
    : TiepNhanChatScreen(ticket: ticket, repo: repo, autofocus: autofocus);

/// A push that names a ticket: a v2 ticket opens; anything else shows the
/// list, as before.
class TiepNhanOpenScreen extends StatefulWidget {
  final String ticketId;
  final TiepNhanRepository repo;
  const TiepNhanOpenScreen({
    super.key,
    required this.ticketId,
    this.repo = const TiepNhanRepository(),
  });

  @override
  State<TiepNhanOpenScreen> createState() => _TiepNhanOpenScreenState();
}

class _TiepNhanOpenScreenState extends State<TiepNhanOpenScreen> {
  late final Future<TiepNhanTicket?> _ticket = _find();

  Future<TiepNhanTicket?> _find() async {
    try {
      final all = await widget.repo.list();
      return all
          .where((t) => t.id == widget.ticketId && t.v2 != null)
          .firstOrNull;
    } catch (_) {
      return null; // the list screen shows the failure and a retry
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<TiepNhanTicket?>(
    future: _ticket,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        // Already on its way: a second tap must not push it again.
        return OpenItem(kind: OpenKind.studentTicket,
          id: widget.ticketId,
          onRefresh: () async {},
          child: const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
        );
      }
      final t = snap.data;
      return t == null
          ? TiepNhanListScreen(repo: widget.repo)
          : tiepNhanTicketScreen(t, widget.repo);
    },
  );
}
