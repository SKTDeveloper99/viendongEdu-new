import 'package:flutter/material.dart';

import '../../data/tiep_nhan_staff_repository.dart';
import '../../services/tiep_nhan_push.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_code_view_model.dart';
import 'tiep_nhan_list_view_model.dart';
import 'tiep_nhan_staff_detail_screen.dart';
import 'tiep_nhan_staff_models.dart';
import 'widgets/code_tab.dart';
import 'widgets/tickets_tab.dart';

/// Tiếp nhận for staff and teachers: "Mã của tôi" and "Phiếu".
class TiepNhanStaffScreen extends StatefulWidget {
  /// 0 = Mã của tôi, 1 = Phiếu (a push opens this one).
  final int initialTab;
  final TiepNhanStaffRepository repo;
  const TiepNhanStaffScreen({
    super.key,
    this.initialTab = 0,
    this.repo = const TiepNhanStaffRepository(),
  });

  @override
  State<TiepNhanStaffScreen> createState() => _TiepNhanStaffScreenState();
}

class _TiepNhanStaffScreenState extends State<TiepNhanStaffScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _tabs = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.initialTab.clamp(0, 1),
  );
  late final _code = TiepNhanCodeViewModel(widget.repo);
  late final _list = TiepNhanListViewModel(widget.repo);
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabs.addListener(_sync);
    tiepNhanPushTick.addListener(_list.refresh);
    _list.refresh();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _sync();
    if (_resumed) _list.refresh();
  }

  /// Poll the code only while it can be seen: first tab, app in front, and
  /// no other screen on top.
  void _sync() {
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    _code.setActive(_tabs.index == 0 && _resumed && current);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    tiepNhanPushTick.removeListener(_list.refresh);
    _tabs.dispose();
    _code.dispose();
    _list.dispose();
    super.dispose();
  }

  Future<void> _open(StaffTicket t) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TiepNhanStaffDetailScreen(ticketId: t.id, repo: widget.repo),
      ),
    );
    if (changed == true) _list.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.vd.bg,
      appBar: AppBar(
        title: const Text('Tiếp nhận'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: context.vd.onHeader,
          unselectedLabelColor: context.vd.onHeader.withValues(alpha: 0.85),
          indicatorColor: context.vd.onHeader,
          tabs: const [
            Tab(height: 52, text: 'Mã của tôi'),
            Tab(height: 52, text: 'Phiếu'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          StaffCodeTab(vm: _code, onOpenTicket: _open),
          StaffTicketsTab(vm: _list, onOpen: _open),
        ],
      ),
    );
  }
}
