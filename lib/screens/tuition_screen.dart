import '../core/network/ems_exception.dart';
import '../components/skeleton.dart';
import 'package:flutter/material.dart';
import '../models/crm_money_tuition.dart';
import '../services/crm_money_api.dart';
import '../services/crm_session_guard.dart';
import '../theme/vd_tokens.dart';
import '../components/tuition_notes.dart';
import '../components/tuition_state_view.dart';

String _fmtAmount(int? amount) => formatTuitionAmount(amount);

String _fmtDate(DateTime? d) => d == null
    ? '–'
    : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class TuitionScreen extends StatefulWidget {
  const TuitionScreen({super.key});
  @override
  State<TuitionScreen> createState() => _TuitionScreenState();
}

class _TuitionScreenState extends State<TuitionScreen> {
  CrmTuitionResponse? _tuition;
  CrmCongNo? _congNo;
  String? _congNoError;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait<Object>([
        CrmMoneyApi.getTuition().then<Object>(
          (value) => value,
          onError: (Object e) => e,
        ),
        CrmMoneyApi.getCongNo().then<Object>(
          (value) => value,
          onError: (Object e) => e,
        ),
      ]);
      if (!mounted) return;
      for (final result in results) {
        if (await handleCrmAuthError(context, result)) return;
      }
      if (results[0] is! CrmTuitionResponse) throw results[0];
      if (!mounted) return;
      setState(() {
        _tuition = results[0] as CrmTuitionResponse;
        _congNo = results[1] is CrmCongNo ? results[1] as CrmCongNo : null;
        _congNoError = _congNo == null ? crmErrorMessage(results[1]) : null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (await handleCrmAuthError(context, e)) return;
      setState(() { _loading = false; _error = crmErrorMessage(e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final payments = _tuition?.payments ?? const <CrmTuitionPayment>[];
    final summary = _tuition?.summary;

    return Scaffold(
      backgroundColor: context.vd.bg,
      body: SafeArea(top: false, child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 48, 16, 20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [context.vd.primary, context.vd.primaryGlow],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius:
                  BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: Row(
              children: [
                _BackButton(),
                SizedBox(width: 8),
                Text(
                  'Học phí',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: context.vd.onPrimary,
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _loading
                ? skeletonList(accentColor: context.vd.primary)
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.error_outline,
                                size: 48, color: context.vd.inkFaint),
                            const SizedBox(height: 12),
                            Text(_error!,
                                style: TextStyle(color: context.vd.inkMuted),
                                textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _fetch,
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: context.vd.primary),
                              child: Text('Thử lại',
                                  style: TextStyle(color: context.vd.onPrimary)),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        color: context.vd.primary,
                        onRefresh: _fetch,
                        child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TuitionNotices(response: _tuition), // bản lưu + thông báo
                  if (_congNoError != null) ...[
                    Text('Chưa tải được công nợ. $_congNoError'),
                    TextButton(onPressed: _fetch, child: const Text('Thử lại')),
                  ],
                  TuitionSummarySection(summary: summary),
                  const SizedBox(height: 12),
                  if (_congNo != null &&
                      summary?.source != 'bang_ke' &&
                      (summary?.showsFigure ?? false))
                    _CongNoCard(congNo: _congNo!),
                  const SizedBox(height: 20),

                  const Text(
                    'Lịch sử giao dịch',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),

                  if (payments.isEmpty)
                    Center(
                      child: Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: Column(
                          children: [
                            Icon(Icons.receipt_long_outlined,
                                size: 64, color: context.vd.inkFaint),
                            SizedBox(height: 12),
                            Text('Không có giao dịch',
                                style: TextStyle(color: context.vd.inkMuted)),
                          ],
                        ),
                      ),
                    )
                  else
                    ...payments.map((t) => _TransactionCard(item: t)),
                ],
              ),
            ),
          ),
        ),
        ],
      )),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Icon(Icons.arrow_back_ios, color: context.vd.onPrimary, size: 20),
      );
}
class _CongNoCard extends StatelessWidget {
  final CrmCongNo congNo;
  const _CongNoCard({required this.congNo});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.vd.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: context.vd.shadow, blurRadius: 6, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Công nợ',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: context.vd.inkMuted)),
          const SizedBox(height: 6),
          if (!congNo.computable || congNo.note != null)
            Text(congNo.note ?? 'Chưa có nghĩa vụ học phí được ghi nhận.',
                style: TextStyle(fontSize: 12, color: context.vd.inkMuted))
          else ...[
            Text('Phải nộp: ${_fmtAmount(congNo.phaiNop)}', style: const TextStyle(fontSize: 12)),
            Text('Đã nộp: ${_fmtAmount(congNo.daNop)}', style: const TextStyle(fontSize: 12)),
            Text('Công nợ: ${_fmtAmount(congNo.congNo)}', style: const TextStyle(fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
class _TransactionCard extends StatelessWidget {
  final CrmTuitionPayment item;
  const _TransactionCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final t = item;
    final isPaid = (t.soTien ?? 0) > 0;
    final color = isPaid ? context.vd.success : context.vd.danger;
    final bgColor = isPaid ? context.vd.successSoft : context.vd.dangerSoft;
    final icon = isPaid ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.vd.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: context.vd.shadow, blurRadius: 6, offset: Offset(0, 3)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (t.loaiPhieuThu ?? '').trim().isEmpty
                        ? '–'
                        : t.loaiPhieuThu!.trim(),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  Text(_fmtDate(t.ngayNop),
                      style: TextStyle(fontSize: 12, color: context.vd.inkMuted)),
                  if ((t.ghiChu ?? '').isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(t.ghiChu!,
                        style: TextStyle(fontSize: 11, color: context.vd.inkMuted),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                  ],
                ],
              ),
            ),
            Text(
              _fmtAmount(t.soTien),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
