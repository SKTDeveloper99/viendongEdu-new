import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../chat_board_list_view_model.dart';
import 'chat_board_row_card.dart';

/// Loading, error, empty, or the rows with paging; pull to refresh.
class ChatBoardResults extends StatelessWidget {
  final ChatBoardListViewModel vm;
  final void Function(String id) onOpen;
  const ChatBoardResults({super.key, required this.vm, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final r = vm.result;
    if (r == null && vm.error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final rows = r?.conversations ?? const [];
    return RefreshIndicator(
      onRefresh: vm.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(12),
        children: [
          if (vm.error != null) ...[
            Text(
              vm.error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: vd.danger),
            ),
            TextButton(onPressed: vm.load, child: const Text('Thử lại')),
          ],
          if (r != null && r.scope == 'shared')
            Text(
              'Các cuộc trao đổi được chia sẻ với bạn',
              style: TextStyle(color: vd.inkMuted),
            ),
          if (r != null && rows.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 48),
              child: Text(
                vm.query.isNotEmpty || vm.target.isNotEmpty
                    ? 'Không có cuộc trao đổi phù hợp.'
                    : r.scope == 'shared'
                    ? 'Chưa có cuộc trao đổi nào được chia sẻ với bạn.'
                    : 'Chưa có cuộc trao đổi nào.',
                textAlign: TextAlign.center,
                style: TextStyle(color: vd.inkMuted),
              ),
            ),
          for (final row in rows)
            ChatBoardRowCard(
              row: row,
              showViewers: r!.canShare,
              onTap: () => onOpen(row.id),
            ),
          if (r != null && (vm.page > 1 || vm.hasNext))
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: vm.page > 1 ? () => vm.goTo(vm.page - 1) : null,
                  child: const Text('Trang trước'),
                ),
                Text(
                  'Trang ${vm.page}/${(r.total / r.pageSize).ceil()}',
                  style: TextStyle(color: vd.inkMuted),
                ),
                TextButton(
                  onPressed: vm.hasNext ? () => vm.goTo(vm.page + 1) : null,
                  child: const Text('Trang sau'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
