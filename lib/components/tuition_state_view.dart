import 'package:flutter/material.dart';

import '../models/crm_money_tuition.dart';
import '../theme/vd_tokens.dart';

/// Shown for a null amount inside a row, and as the sentence when the server
/// sent none. The student screen never says "Đang đối chiếu".
const tuitionNoSlipText = 'Phòng Kế toán chưa lập phiếu học phí học kỳ này';
const tuitionNotApplicableText =
    'Lớp của bạn không áp dụng học phí theo học kỳ.';

// LUẬT TIỀN: hiện NGUYÊN VĂN số máy chủ; null = "—", không bao giờ 0.
String formatTuitionAmount(int? amount) {
  if (amount == null) return '—';
  final s = amount.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '${amount < 0 ? '-' : ''}${buf.toString()} đ';
}

/// The summary part of the student tuition screen, by the server's state.
class TuitionSummarySection extends StatelessWidget {
  final CrmTuitionSummary? summary;
  const TuitionSummarySection({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final state = s?.effectiveState ?? 'chua_lap_phieu';
    return Column(
      children: [
        if (s != null && state == 'figure') _FigureCards(summary: s),
        if (state == 'chua_lap_phieu')
          _QuietCard(text: s?.moneyUnknownReason ?? tuitionNoSlipText),
        if (state == 'khong_ap_dung')
          Text(
            tuitionNotApplicableText,
            style: TextStyle(fontSize: 13, color: context.vd.inkFaint),
          ),
        if (s != null && (s.otherReceipts.total ?? 0) != 0)
          _OtherReceipts(receipts: s.otherReceipts),
      ],
    );
  }
}

class _QuietCard extends StatelessWidget {
  final String text;
  const _QuietCard({required this.text});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.vd.surface,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: context.vd.shadow,
          blurRadius: 6,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Text(text, style: TextStyle(fontSize: 14, color: context.vd.ink)),
  );
}

class _FigureCards extends StatelessWidget {
  final CrmTuitionSummary summary;
  const _FigureCards({required this.summary});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final labels = s.labels;
    final neutral = labels?.leftTone == 'neutral';
    final onPrimaryDim = context.vd.onPrimary.withValues(alpha: 0.7);
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [context.vd.primary, context.vd.accent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: context.vd.shadow,
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                labels?.total ?? 'Tổng học phí phải đóng',
                style: TextStyle(color: onPrimaryDim, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Text(
                formatTuitionAmount(s.owedTotal),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: context.vd.onPrimary,
                ),
              ),
              const SizedBox(height: 4),
              if (s.paymentStatus != null)
                Text(
                  s.paymentStatus!,
                  style: TextStyle(color: onPrimaryDim, fontSize: 12),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MiniCard(
                icon: Icons.check_circle_outline,
                label: labels?.paid ?? 'Đã đóng',
                text: formatTuitionAmount(s.paid),
                color: context.vd.success,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniCard(
                icon: Icons.account_balance_wallet_outlined,
                label: labels?.left ?? 'Còn lại',
                text: formatTuitionAmount(s.balance),
                color: neutral ? context.vd.ink : context.vd.danger,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OtherReceipts extends StatelessWidget {
  final CrmOtherReceipts receipts;
  const _OtherReceipts({required this.receipts});

  @override
  Widget build(BuildContext context) {
    final r = receipts;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.vd.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: context.vd.shadow,
              blurRadius: 6,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Khoản thu khác (không phải học phí)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: context.vd.inkFaint,
              ),
            ),
            const SizedBox(height: 6),
            if ((r.mienGiamKhenThuong ?? 0) != 0)
              Text(
                'Miễn giảm/khen thưởng: ${formatTuitionAmount(r.mienGiamKhenThuong)}',
                style: const TextStyle(fontSize: 12),
              ),
            if ((r.lePhiKhac ?? 0) != 0)
              Text(
                'Lệ phí khác: ${formatTuitionAmount(r.lePhiKhac)}',
                style: const TextStyle(fontSize: 12),
              ),
            if ((r.hoanPhi ?? 0) != 0)
              Text(
                'Hoàn phí: ${formatTuitionAmount(r.hoanPhi)}',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String text;
  final Color color;

  const _MiniCard({
    required this.icon,
    required this.label,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.vd.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: context.vd.shadow,
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: context.vd.inkFaint),
                ),
                const SizedBox(height: 2),
                // A money figure is never cut ("14.368.00…"): it shrinks to fit.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    text,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
