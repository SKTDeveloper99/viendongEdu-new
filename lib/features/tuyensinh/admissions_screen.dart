import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/admissions_test_repository.dart';
import '../../theme/vd_tokens.dart';
import 'admissions_season.dart';
import 'admissions_view_model.dart';
import 'widgets/admission_confirmation.dart';
import 'widgets/admissions_queue.dart';

class AdmissionsScreen extends StatefulWidget {
  const AdmissionsScreen({super.key});

  @override
  State<AdmissionsScreen> createState() => _AdmissionsScreenState();
}

class _AdmissionsScreenState extends State<AdmissionsScreen>
    with WidgetsBindingObserver {
  late final vm = AdmissionsViewModel(AdmissionsTestRepository());
  Timer? _timer;
  bool _deciding = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  void _start() {
    _timer?.cancel();
    if (!_deciding) unawaited(vm.refresh());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_deciding && ModalRoute.of(context)?.isCurrent == true) {
        unawaited(vm.refresh());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    vm.dispose();
    super.dispose();
  }

  Future<void> _act(AdmissionsRow row) async {
    if (_deciding || !vm.canWrite) return;
    _deciding = true;
    try {
      final lead = row['cloudgo_lead_id'] ?? row['external_id'];
      final claimed = row['cloudgo_lead_id'] != null;
      final admitted = row['admitted_at'] != null;
      final selected = await confirmAdmissionStep(
        context,
        row,
        vm.data!.advisers,
      );
      if (!mounted || selected == null) return;
      if (!claimed) {
        await vm.claim('$lead');
      } else if (!admitted) {
        await vm.admit('${row['id']}', selected);
      } else {
        await vm.credit('${row['id']}', selected);
      }
      if (mounted && vm.error == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã cập nhật lead TEST #$lead'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } finally {
      _deciding = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.vd;
    return DefaultTabController(
      length: 2,
      child: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final snapshot = vm.data;
          return Scaffold(
            backgroundColor: c.bg,
            appBar: AppBar(
              title: const Text('Tuyển sinh 2027'),
              actions: [
                IconButton(
                  tooltip: 'Tải lại',
                  onPressed: vm.busy || vm.denied ? null : vm.refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
              bottom: TabBar(
                labelColor: c.onHeader,
                unselectedLabelColor: c.onHeader.withValues(alpha: 0.82),
                indicatorColor: c.onHeader,
                tabs: const [
                  Tab(text: 'Kế hoạch'),
                  Tab(text: 'Đối soát'),
                ],
              ),
            ),
            body: SafeArea(
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    color: c.warningSoft,
                    child: Text(
                      'CHẠY THỬ · Không tính vào KPI thật',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: c.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 3,
                    child: vm.busy ? const LinearProgressIndicator() : null,
                  ),
                  Expanded(
                    child: snapshot == null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    vm.error ?? 'Đang tải…',
                                    textAlign: TextAlign.center,
                                  ),
                                  if (!vm.denied && !vm.busy)
                                    TextButton(
                                      onPressed: vm.refresh,
                                      child: const Text('Thử lại'),
                                    ),
                                ],
                              ),
                            ),
                          )
                        : TabBarView(
                            children: [
                              _page(
                                'season',
                                AdmissionsSeason(season: snapshot.season),
                              ),
                              _page(
                                'queue',
                                AdmissionsQueue(
                                  snapshot: snapshot,
                                  onAction: vm.canWrite ? _act : null,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _page(String key, Widget child) => RefreshIndicator(
    onRefresh: vm.refresh,
    child: ListView(
      key: PageStorageKey(key),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 30),
      children: [child],
    ),
  );
}
