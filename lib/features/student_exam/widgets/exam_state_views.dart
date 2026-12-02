import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';

class ExamErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ExamErrorView({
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
          Icon(Icons.error_outline, size: 48, color: context.vd.inkMuted),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.vd.ink),
            ),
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

class ExamEmptyView extends StatelessWidget {
  final Future<void> Function() onRefresh;
  const ExamEmptyView({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 80),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.event_busy, size: 64, color: context.vd.inkMuted),
                const SizedBox(height: 12),
                Text(
                  'Không có lịch thi',
                  style: TextStyle(color: context.vd.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
