import 'package:flutter/material.dart';

import '../../data/tiep_nhan_repository.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_models.dart';
import 'tiep_nhan_open_screen.dart';
import 'tiep_nhan_ui.dart';

/// "Phiếu của tôi": the student's tickets, newest first.
class TiepNhanListScreen extends StatefulWidget {
  final TiepNhanRepository repo;
  const TiepNhanListScreen({super.key, this.repo = const TiepNhanRepository()});

  @override
  State<TiepNhanListScreen> createState() => _TiepNhanListScreenState();
}

class _TiepNhanListScreenState extends State<TiepNhanListScreen> {
  List<TiepNhanTicket>? _tickets;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final t = await widget.repo.list();
      if (mounted) {
        setState(() {
          _tickets = t;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = tiepNhanErrorText(e));
    }
  }

  Future<void> _open(TiepNhanTicket t) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => tiepNhanTicketScreen(t, widget.repo),
      ),
    );
    // A v2 ticket changes by being read and written; always reload it.
    if (changed == true || t.v2 != null) _load();
  }

  @override
  Widget build(BuildContext context) {
    final tickets = _tickets;
    return Scaffold(
      backgroundColor: context.vd.bg,
      appBar: AppBar(title: const Text('Phiếu của tôi')),
      body: tickets == null
          ? (_error != null
                ? TiepNhanMessage(_error!, onRetry: _load)
                : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: tickets.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        TiepNhanMessage('Bạn chưa có phiếu nào.'),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: tickets.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _Row(
                        ticket: tickets[i],
                        onTap: () => _open(tickets[i]),
                      ),
                    ),
            ),
    );
  }
}

class _Row extends StatelessWidget {
  final TiepNhanTicket ticket;
  final VoidCallback onTap;
  const _Row({required this.ticket, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Material(
      color: vd.surfaceAlt,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: vd.hairline),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tiepNhanTitle(ticket),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: vd.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        ticket.staffName,
                        tiepNhanTime(ticket.when),
                      ].where((s) => s.isNotEmpty).join(' · '),
                      style: TextStyle(fontSize: 13, color: vd.inkMuted),
                    ),
                    TiepNhanTransferLine(ticket),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TiepNhanStatusChip(ticket),
            ],
          ),
        ),
      ),
    );
  }
}
