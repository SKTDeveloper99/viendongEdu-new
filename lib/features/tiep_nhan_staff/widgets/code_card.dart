import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../theme/vd_tokens.dart';
import '../tiep_nhan_code_view_model.dart';
import '../tiep_nhan_staff_models.dart';

/// QR (dark on white), the 6 digits big, and the countdown bar.
class StaffCodeCard extends StatelessWidget {
  final TiepNhanCodeViewModel vm;
  final StaffCode code;
  const StaffCodeCard({super.key, required this.vm, required this.code});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final secs = vm.left.inSeconds.clamp(0, 999);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: vd.qrPaper,
            borderRadius: BorderRadius.circular(12),
          ),
          child: QrImageView(
            data: code.qr,
            size: 200,
            padding: EdgeInsets.zero,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
            backgroundColor: vd.qrPaper,
            eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: vd.qrInk),
            dataModuleStyle: QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: vd.qrInk,
            ),
          ),
        ),
        const SizedBox(height: 16),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            code.spaced,
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w800,
              letterSpacing: 4,
              color: vd.ink,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: vm.fraction, minHeight: 8),
        ),
        const SizedBox(height: 8),
        Text('Còn $secs giây, mã tự đổi', style: TextStyle(color: vd.inkMuted)),
      ],
    );
  }
}
