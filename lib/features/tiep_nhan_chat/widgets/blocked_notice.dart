import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../chat_models.dart';
import 'move_sheet.dart';

const staffKeepsTicketText =
    'Phiếu vẫn là của bạn đến khi sinh viên bấm Đã xong.';

/// Why nothing more can be typed, with the way forward.
class ChatBlockedNotice extends StatelessWidget {
  final TiepNhanV2 v2;
  final bool staff;
  final VoidCallback onMove;
  final VoidCallback? onOpenMoved;
  const ChatBlockedNotice({
    super.key,
    required this.v2,
    required this.onMove,
    this.staff = false,
    this.onOpenMoved,
  });

  static String? textFor(TiepNhanV2 v2, {required bool staff}) =>
      switch (v2.chat?.blocked) {
        'limit' =>
          'Phiếu đã đủ 20 tin nhắn. Hãy chuyển sang Hỏi nhà trường để trao '
              'đổi tiếp.',
        'expired' =>
          'Phiếu đã quá 7 ngày. Hãy chuyển sang Hỏi nhà trường để trao đổi '
              'tiếp.',
        'waiting_student' when staff => staffKeepsTicketText,
        'moved' => movedToQuestionsText,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final text = textFor(v2, staff: staff);
    if (text == null) return const SizedBox.shrink();
    final blocked = v2.chat?.blocked;
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.vd.infoSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: TextStyle(color: context.vd.ink)),
          if (v2.canMove && (blocked == 'limit' || blocked == 'expired')) ...[
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: onMove,
              child: const Text(
                moveToQuestionsLabel,
                textAlign: TextAlign.center,
              ),
            ),
          ],
          if (blocked == 'moved' && onOpenMoved != null) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: onOpenMoved,
              child: const Text('Mở cuộc trao đổi'),
            ),
          ],
        ],
      ),
    );
  }
}

/// App bar menu: moving is allowed at any time while the server says so.
class MoveMenu extends StatelessWidget {
  final VoidCallback onMove;
  const MoveMenu({super.key, required this.onMove});

  @override
  Widget build(BuildContext context) => PopupMenuButton<void>(
    tooltip: 'Thêm',
    itemBuilder: (_) => [
      PopupMenuItem(onTap: onMove, child: const Text(moveToQuestionsLabel)),
    ],
  );
}
