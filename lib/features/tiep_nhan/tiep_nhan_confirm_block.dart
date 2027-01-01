import 'package:flutter/material.dart';

import '../../data/tiep_nhan_repository.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_models.dart';
import 'tiep_nhan_ui.dart';

/// "Bạn có gặp … không?" on a ticket the staff entered by hand.
class TiepNhanConfirmBlock extends StatefulWidget {
  final TiepNhanTicket ticket;
  final TiepNhanRepository repo;
  final VoidCallback onDone;
  const TiepNhanConfirmBlock({
    super.key,
    required this.ticket,
    required this.repo,
    required this.onDone,
  });

  @override
  State<TiepNhanConfirmBlock> createState() => _TiepNhanConfirmBlockState();
}

class _TiepNhanConfirmBlockState extends State<TiepNhanConfirmBlock> {
  bool _busy = false;

  Future<void> _confirm(bool yes) async {
    if (!yes) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Bạn không có buổi gặp này?'),
          content: const Text(
            'Phiếu sẽ được đánh dấu để nhà trường kiểm tra lại.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Xác nhận'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _busy = true);
    try {
      await widget.repo.confirm(widget.ticket.id, yes: yes);
      if (!mounted) return;
      tiepNhanSnack(context, 'Đã ghi nhận câu trả lời của bạn.');
      widget.onDone();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      tiepNhanSnack(context, tiepNhanErrorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        Text(
          'Bạn có gặp ${t.staffName} lúc ${tiepNhanTime(t.when)} không?',
          style: TextStyle(fontWeight: FontWeight.w700, color: context.vd.ink),
        ),
        const SizedBox(height: 10),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: _busy ? null : () => _confirm(true),
          child: const Text('Đúng, là tôi'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: _busy ? null : () => _confirm(false),
          child: const Text('Tôi không có buổi gặp này'),
        ),
      ],
    );
  }
}
