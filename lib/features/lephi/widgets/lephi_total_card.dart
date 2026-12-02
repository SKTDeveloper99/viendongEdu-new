import 'package:flutter/material.dart';

import '../../../models/crm_money_fees.dart';
import '../../../theme/vd_tokens.dart';
import 'lephi_format.dart';

/// Tổng — LUẬT TIỀN: hiện đúng số máy chủ trả, không cộng lệ phí + miễn giảm
/// + hoàn phí lại với nhau (ba khoản khác luật nhau).
class LePhiTotalCard extends StatelessWidget {
  final CrmFeeTotals? totals;
  const LePhiTotalCard({super.key, required this.totals});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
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
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lệ phí khác',
                style: TextStyle(
                  color: context.vd.onPrimary.withValues(alpha: 0.7),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                fmtAmount(totals?.lePhiKhac),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: context.vd.onPrimary,
                ),
              ),
              if ((totals?.mienGiamKhenThuong ?? 0) != 0) ...[
                const SizedBox(height: 6),
                Text(
                  'Miễn giảm/khen thưởng: ${fmtAmount(totals?.mienGiamKhenThuong)}',
                  style: TextStyle(
                    color: context.vd.onPrimary.withValues(alpha: 0.7),
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: context.vd.surface.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.receipt_long,
              color: context.vd.onPrimary,
              size: 24,
            ),
          ),
        ],
      ),
    );
  }
}
