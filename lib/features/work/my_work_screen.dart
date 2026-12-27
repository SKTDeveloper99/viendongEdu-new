import 'package:flutter/material.dart';

import '../../services/app_session.dart';
import '../../services/crm_session_guard.dart';
import '../../services/crm_api_service.dart';
import '../../theme/vd_tokens.dart';
import '../../utils/snack.dart';
import 'piece_screen.dart';
import '../work_home/hub_screens.dart' show GiveTaskScreen;
import 'work_api.dart';
import '../work_home/app_me_api.dart';
import '../../components/vd_loader.dart';
import 'bulk_review_screen.dart';
import 'nickname_screen.dart';
import 'work_switch.dart';

part 'my_work_screen_parts_1.dart';
part 'my_work_screen_parts_2.dart';
part 'my_work_card.dart';

/// "Việc của tôi", native (Overlord slice): work I received, work I gave,
/// and the hand-ins waiting for me. A piece always opens on ONE screen
/// ([PieceScreen]) whichever list, bell or calendar line it came from.
class MyWorkScreen extends StatefulWidget {
  final int initialTab;
  const MyWorkScreen({super.key, this.initialTab = 0});

  @override
  State<MyWorkScreen> createState() => _MyWorkScreenState();
}

class _MyWorkScreenState extends State<MyWorkScreen> {
  List<Map<String, dynamic>>? _received;

  List<Map<String, dynamic>>? _given;

  /// Việc phối hợp (`/v1/tasks/partnered`); null = none or an older server.
  List<Map<String, dynamic>>? _partnered;

  /// Pieces whose bell I switched off in this session.
  final Set<String> _muted = {};

  String? _receivedError;

  String? _givenError;

  /// Hand-ins waiting for me as the home lists them (`/auth/app/me`
  /// counts.queue): pieces given inside a Nhóm, or past the first 200 of
  /// `?created_by=me` (the server lists undated pieces last), are still here.
  List<Map<String, dynamic>> _reviewQueue = const [];

  /// Hand-ins from the home's queue that the given list does not hold.
  List<Map<String, dynamic>> get _extraReviews {
    final known = {for (final t in _toReview) '${t['id']}'};
    return _reviewQueue
        .where((q) => !known.contains('${q['task_id']}'))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    WorkSwitch.v2.addListener(_onSwitch);
    _load();
  }

  void _onSwitch() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WorkSwitch.v2.removeListener(_onSwitch);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final tabs = <Tab>[
      Tab(
        text:
            'Tôi nhận${_received == null ? '' : ' (${_openReceived.length})'}',
      ),
      // Order agreed for the Overlord home: Tôi nhận / Chờ duyệt / Tôi giao.
      if (_gives)
        Tab(
          text:
              '${WorkSwitch.v2.value ? 'Cần duyệt' : 'Chờ duyệt'}${_given == null && _reviewQueue.isEmpty ? '' : ' (${_toReview.fold<int>(0, (s, t) => s + _waiting(t)) + _extraReviews.length})'}',
        ),
      if (_gives)
        Tab(
          text: 'Tôi giao${_given == null ? '' : ' (${_activeGiven.length})'}',
        ),
    ];
    return DefaultTabController(
      length: tabs.length,
      initialIndex: widget.initialTab.clamp(0, tabs.length - 1),
      child: Scaffold(
        backgroundColor: vd.bg,
        // "+ Giao việc" is also here, for those who can give work.
        floatingActionButton: AppSession.instance.canAssign
            ? FloatingActionButton.extended(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const GiveTaskScreen()),
                  );
                  _load();
                },
                icon: const Icon(Icons.add),
                label: const Text('Giao việc'),
              )
            : null,
        appBar: AppBar(
          title: const Text('Việc của tôi'),
          actions: [
            // Build 2 (server switch): the names I use for colleagues.
            if (WorkSwitch.v2.value && _gives)
              IconButton(
                key: const ValueKey('work-nicknames'),
                tooltip: 'Biệt danh',
                icon: const Icon(Icons.badge_outlined),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const NicknameScreen()),
                ),
              ),
          ],
          bottom: TabBar(
            tabs: tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: vd.onHeader,
            unselectedLabelColor: vd.onHeader.withValues(alpha: 0.85),
            indicatorColor: vd.onHeader,
          ),
        ),
        body: TabBarView(
          children: [
            _receivedTab(),
            if (_gives) _reviewTab(),
            if (_gives) _givenTab(),
          ],
        ),
      ),
    );
  }

  // Lets the extensions in this library's parts call setState.
  void _set(VoidCallback f) => setState(f);
}
