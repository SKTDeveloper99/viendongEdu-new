import 'package:flutter/material.dart';

import '../../../models/crm_money_fees.dart';
import '../../../theme/vd_tokens.dart';
import 'lephi_format.dart';

class LePhiCard extends StatelessWidget {
  final CrmFeeItem item;
  const LePhiCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: context.vd.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.receipt_long,
              color: context.vd.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.loaiPhieuThu ?? '–',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  // Không có hkten (tên học kỳ) từ endpoint này — hiện mã
                  // học kỳ nguyên văn (vd. "261") thay vì bịa một nhãn.
                  item.semesterCode ?? '–',
                  style: TextStyle(fontSize: 12, color: context.vd.inkFaint),
                ),
                if ((item.ghiChu ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.ghiChu!,
                    style: TextStyle(fontSize: 11, color: context.vd.inkFaint),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                fmtAmount(item.soTien),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: context.vd.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                fmtDate(item.ngayNop),
                style: TextStyle(fontSize: 11, color: context.vd.inkFaint),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
