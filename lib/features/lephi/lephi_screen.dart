import 'package:flutter/material.dart';

import '../../data/lephi_repository.dart';
import '../../models/crm_money_fees.dart';
import '../../services/crm_session_guard.dart';
import '../../theme/vd_tokens.dart';
import 'lephi_view_model.dart';
import 'widgets/lephi_card.dart';
import 'widgets/lephi_state_views.dart';
import 'widgets/lephi_total_card.dart';

// ── Screen — thay ApiService.getLePhi (IMS hocvien/lephi) bằng
// CrmMoneyApi.getFees (GET /api/student/me/fees). ──────────────────────────
class LePhiScreen extends StatefulWidget {
  /// Tests may inject a view model; otherwise the screen owns its own.
  final LePhiViewModel? viewModel;
  const LePhiScreen({super.key, this.viewModel});

  @override
  State<LePhiScreen> createState() => _LePhiScreenState();
}

class _LePhiScreenState extends State<LePhiScreen> {
  late final LePhiViewModel _vm;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _vm = widget.viewModel ?? LePhiViewModel(const LePhiRepository());
    _vm.addListener(_onChanged);
    _vm.load();
  }

  @override
  void dispose() {
    _vm.removeListener(_onChanged);
    if (_ownsViewModel) _vm.dispose();
    super.dispose();
  }

  // A 401 clears the session and returns to the login screen.
  void _onChanged() {
    final error = _vm.authError;
    if (error != null && mounted) handleCrmAuthError(context, error);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.vd.bg,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: ListenableBuilder(
                listenable: _vm,
                builder: (context, _) => _content(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 48, 16, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [context.vd.primary, context.vd.primaryGlow],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(
              Icons.arrow_back_ios,
              color: context.vd.onPrimary,
              size: 20,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Lệ phí',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: context.vd.onPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) {
    if (_vm.loading) {
      return Center(
        child: CircularProgressIndicator(color: context.vd.primary),
      );
    }
    if (_vm.error != null) {
      return LePhiErrorView(message: _vm.error!, onRetry: _vm.load);
    }
    final items = _vm.data?.items ?? const <CrmFeeItem>[];
    if (items.isEmpty) return LePhiEmptyView(onRefresh: _vm.load);
    final totals = _vm.data?.totals;
    return RefreshIndicator(
      onRefresh: _vm.load,
      color: context.vd.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          LePhiTotalCard(totals: totals),
          if (totals?.paidSideContaminated == true)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.vd.accentSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: context.vd.primary,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Có phiếu thu cần rà soát. Vui lòng liên hệ Phòng Kế toán để kiểm tra số liệu.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ...items.map((t) => LePhiCard(item: t)),
        ],
      ),
    );
  }
}
