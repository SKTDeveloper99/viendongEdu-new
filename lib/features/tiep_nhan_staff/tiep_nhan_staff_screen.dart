import 'package:flutter/material.dart';

import '../../data/student_support_repository.dart';
import '../../data/tiep_nhan_staff_repository.dart';
import '../../models/support_request.dart';
import '../../services/tiep_nhan_push.dart';
import '../../theme/vd_tokens.dart';
import '../student_support/support_list_view_model.dart';
import '../student_support/support_request_screen.dart';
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
  final StudentSupportRepository supportRepo;
  const TiepNhanStaffScreen({
    super.key,
    this.initialTab = 0,
    this.repo = const TiepNhanStaffRepository(),
    this.supportRepo = const StudentSupportRepository(),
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
  late final _support = SupportListViewModel(widget.supportRepo);
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabs.addListener(_sync);
    tiepNhanPushTick.addListener(_refresh);
    _refresh();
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
    if (_resumed) _refresh();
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
    tiepNhanPushTick.removeListener(_refresh);
    _tabs.dispose();
    _code.dispose();
    _list.dispose();
    _support.dispose();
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
    // A move to Hỏi nhà trường changes both lists.
    if (changed == true) _refresh();
  }

  void _refresh() {
    _list.refresh();
    _support.refresh();
  }

  Future<void> _openSupport(SupportRequest r) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SupportRequestScreen(
          requestId: r.id,
          repository: widget.supportRepo,
        ),
      ),
    );
    if (mounted) _support.refresh();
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
          StaffTicketsTab(
            vm: _list,
            onOpen: _open,
            support: _support,
            onOpenSupport: _openSupport,
          ),
        ],
      ),
    );
  }
}
