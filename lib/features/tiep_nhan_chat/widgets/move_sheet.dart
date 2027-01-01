import 'package:flutter/material.dart';

import '../../../services/offline_snapshot.dart';
import '../../../theme/vd_tokens.dart';
import 'draft_form.dart';

const moveToQuestionsLabel = 'Chuyển sang Hỏi nhà trường';
const movedToQuestionsText = 'Đã chuyển sang Hỏi nhà trường.';

/// "Trao đổi tiếp ở Hỏi nhà trường". [onMove] throws when it fails; the
/// result is true once the ticket has moved.
Future<bool> showMoveSheet(
  BuildContext context, {
  required String ticketId,
  required String staffName,
  required Future<void> Function(String text) onMove,
}) async {
  final moved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(ctx).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Trao đổi tiếp ở Hỏi nhà trường',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: ctx.vd.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$staffName vẫn là người phụ trách.',
            style: TextStyle(color: ctx.vd.inkMuted),
          ),
          const SizedBox(height: 12),
          DraftForm(
            draftKey: 'tn_move_$ticketId',
            label: 'Nội dung cần trao đổi tiếp',
            button: 'Chuyển',
            maxChars: 2000,
            // A message typed but not sent is offered here, never sent alone.
            prefill: () async {
              final value = await OfflineSnapshot.loadDraft(
                'tn_chat_$ticketId',
              );
              final data = value?.data;
              return data is Map ? data['text']?.toString() ?? '' : '';
            },
            onSubmit: (text) async {
              await onMove(text);
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
          ),
        ],
      ),
    ),
  );
  return moved == true;
}
