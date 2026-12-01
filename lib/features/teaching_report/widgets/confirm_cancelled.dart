import 'package:flutter/material.dart';

/// "Buổi học nghỉ" reports the session as not held (LAW T-28): one slip of
/// the thumb under the send button would do that, so it asks once.
Future<bool> confirmClassCancelled(BuildContext context, String title) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Báo buổi học này nghỉ?'),
      content: Text(title),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Thôi'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Báo nghỉ'),
        ),
      ],
    ),
  );
  return ok == true;
}
