import 'package:flutter/material.dart';

import '../chat_board_thread_view_model.dart';
import 'add_viewer_form.dart';
import 'viewer_list.dart';

/// "Ai được xem" (admins): who sees this conversation, remove, add.
Future<void> showViewersSheet(
  BuildContext context,
  ChatBoardThreadViewModel vm,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (ctx) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
    child: ListenableBuilder(
      listenable: vm,
      builder: (ctx, _) {
        final d = vm.detail;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: d == null || !d.canShare
              ? Text(vm.gone ?? 'Bạn không còn quyền chia sẻ.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ViewerList(viewers: d.viewers, vm: vm),
                    const Divider(height: 24),
                    AddViewerForm(vm: vm),
                  ],
                ),
        );
      },
    ),
  ),
);
