import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import '../gate/gate_host.dart';

import '../../core/app_route_observer.dart';
import '../../data/student_home_repository.dart';
import '../../screens/student_board_screen.dart';
import '../../services/crm_session_guard.dart';
import 'student_home_view_model.dart';
import 'widgets/dashboard_tab.dart';
import 'widgets/home_bottom_nav.dart';
import 'widgets/profile_tab.dart';
import 'widgets/qr_tab.dart';
import '../../theme/vd_motion.dart';
import '../../theme/vd_tokens.dart';
import '../../services/resume_gate.dart';

/// Student home ("Trang chủ") with three tabs: dashboard, QR and profile.
/// Layout, navigation and dialogs only; state lives in
/// [StudentHomeViewModel].
class HomeScreen extends StatefulWidget {
  /// Tests may inject a view model; otherwise the screen owns its own.
  final StudentHomeViewModel? viewModel;
  const HomeScreen({super.key, this.viewModel});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver, RouteAware {
  late final StudentHomeViewModel _vm;
  late final bool _ownsViewModel;
  int _currentIndex = 0;
  bool _scheduleExpanded = true;
  bool _authHandled = false;
  final _resume = ResumeGate();
  ModalRoute<void>? _route;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _vm =
        widget.viewModel ?? StudentHomeViewModel(const StudentHomeRepository());
    _vm.addListener(_onChanged);
    _vm.start();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = ModalRoute.of(context);
    if (r != null && r != _route) {
      if (_route != null) appRouteObserver.unsubscribe(this);
      _route = r;
      appRouteObserver.subscribe(this, r);
    }
  }

  // Back on the home from any screen above it: today's list, not yesterday's.
  @override
  void didPopNext() => _vm.checkDay();

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _vm.removeListener(_onChanged);
    _vm.stopClock();
    if (_ownsViewModel) _vm.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_resume.shouldRefresh(state)) {
      _vm.refresh();
    } else if (state == AppLifecycleState.resumed) {
      _vm.checkDay();
    }
  }

  // A 401 clears the session and returns to the login screen; a pending
  // "must read" prompt pushes the board once, then reloads it.
  void _onChanged() {
    if (_vm.unauthorized) {
      if (!_authHandled && mounted) {
        _authHandled = true;
        handleCrmAuthError(context, _vm.authError!);
      }
    } else {
      _authHandled = false;
    }
    if (_vm.takeMustReadPrompt()) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const StudentBoardScreen()),
        );
        _vm.loadBoard();
      });
    }
  }

  Future<void> _logout() async {
    await _vm.logout();
    if (!mounted) return;
    // Straight to login, clearing the stack (splash then login was a
    // double page turn — owner report 2026-10-14).
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  Widget _tab() => switch (_currentIndex) {
    0 => DashboardTab(
      vm: _vm,
      scheduleExpanded: _scheduleExpanded,
      onToggleExpanded: () =>
          setState(() => _scheduleExpanded = !_scheduleExpanded),
    ),
    1 => QrTab(vm: _vm),
    _ => ProfileTab(vm: _vm, onLogout: _logout),
  };

  @override
  Widget build(BuildContext context) {
    return GateHost(child: Scaffold(
      backgroundColor: context.vd.bg,
      body: PageTransitionSwitcher(
        duration: VdMotion.of(context).standard,
        transitionBuilder: (child, primary, secondary) => FadeThroughTransition(
          animation: primary,
          secondaryAnimation: secondary,
          fillColor: context.vd.bg,
          child: child,
        ),
        child: KeyedSubtree(
          key: ValueKey<int>(_currentIndex),
          child: ListenableBuilder(listenable: _vm, builder: (_, _) => _tab()),
        ),
      ),
      bottomNavigationBar: HomeBottomNav(
        currentIndex: _currentIndex,
        onSelect: (i) => setState(() => _currentIndex = i),
      ),
    ));
  }
}
