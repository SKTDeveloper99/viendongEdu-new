import 'package:flutter/material.dart';

/// "Trả lại phiếu": the reason, at least 10 characters; null = cancelled.
Future<String?> askGiveBackReason(BuildContext context) async {
  final c = TextEditingController();
  final reason = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Trả lại phiếu'),
        content: TextField(
          controller: c,
          minLines: 2,
          maxLines: 4,
          autofocus: true,
          onChanged: (_) => set(() {}),
          decoration: InputDecoration(
            labelText: 'Lý do (ít nhất 10 ký tự)',
            counterText: '${c.text.trim().length}/10',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: c.text.trim().length >= 10
                ? () => Navigator.pop(ctx, c.text)
                : null,
            child: const Text('Trả lại'),
          ),
        ],
      ),
    ),
  );
  c.dispose();
  return reason;
}
