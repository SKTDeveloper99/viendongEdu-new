import 'package:flutter/material.dart';

import '../../data/tiep_nhan_repository.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_models.dart';
import 'tiep_nhan_open_screen.dart';
import 'tiep_nhan_ui.dart';

/// Shown after a successful claim.
class TiepNhanSuccessScreen extends StatelessWidget {
  final TiepNhanTicket ticket;
  final TiepNhanRepository repo;
  const TiepNhanSuccessScreen({
    super.key,
    required this.ticket,
    this.repo = const TiepNhanRepository(),
  });

  void _notThisPerson(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Không phải người này?'),
        content: const Text(
          'Hãy báo ngay cho người tiếp bạn để họ hủy phiếu này.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final lines = [
      ticket.staffName,
      if (ticket.desk != null) ticket.desk!,
      tiepNhanTime(ticket.when),
      ticket.ticketNo,
    ].where((s) => s.isNotEmpty);
    return Scaffold(
      backgroundColor: vd.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 48),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: vd.successSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 64,
                      color: vd.success,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Đã ghi nhận buổi gặp',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: vd.ink,
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final (i, s) in lines.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        s,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: i == 0 ? 20 : 15,
                          fontWeight: i == 0
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: i == 0 ? vd.ink : vd.inkMuted,
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => tiepNhanTicketScreen(
                            ticket,
                            repo,
                            autofocus: true,
                          ),
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('Xem phiếu'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _notThisPerson(context),
                    child: const Text('Không phải người này?'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Xong'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
