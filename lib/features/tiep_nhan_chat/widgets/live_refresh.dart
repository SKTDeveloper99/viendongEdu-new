import 'dart:async';

import 'package:flutter/material.dart';

import '../../../services/tiep_nhan_push.dart';

/// Refreshes an open ticket every 10 s and on its push, only while this
/// screen is on top and the app is in front.
class LiveTicketRefresh extends StatefulWidget {
  final String ticketId;
  final Future<void> Function() onRefresh;
  final Widget child;
  const LiveTicketRefresh({
    super.key,
    required this.ticketId,
    required this.onRefresh,
    required this.child,
  });

  static const every = Duration(seconds: 10);

  @override
  State<LiveTicketRefresh> createState() => _LiveTicketRefreshState();
}

class _LiveTicketRefreshState extends State<LiveTicketRefresh>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    tiepNhanPushTick.addListener(_onPush);
    _start();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(LiveTicketRefresh.every, (_) => _refresh());
  }

  void _refresh() {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    widget.onRefresh();
  }

  void _onPush() {
    final id = tiepNhanPushTicketId;
    if (id == null || id == widget.ticketId) _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
      _refresh();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    tiepNhanPushTick.removeListener(_onPush);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
