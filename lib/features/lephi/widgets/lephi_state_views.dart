import 'package:flutter/material.dart';

import '../../../components/refreshable_empty.dart';
import '../../../theme/vd_tokens.dart';

class LePhiErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const LePhiErrorView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 48, color: context.vd.inkFaint),
          const SizedBox(height: 12),
          Text(
            message,
            style: TextStyle(color: context.vd.inkFaint),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onRetry,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.vd.primary,
            ),
            child: Text(
              'Thử lại',
              style: TextStyle(color: context.vd.onPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class LePhiEmptyView extends StatelessWidget {
  final Future<void> Function() onRefresh;
  const LePhiEmptyView({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return RefreshableEmpty(
      onRefresh: onRefresh,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 64,
            color: context.vd.inkFaint,
          ),
          SizedBox(height: 12),
          Text('Không có lệ phí', style: TextStyle(color: context.vd.inkFaint)),
        ],
      ),
    );
  }
}
