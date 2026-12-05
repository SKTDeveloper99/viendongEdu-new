import 'package:flutter/material.dart';

import '../theme/vd_tokens.dart';

/// What the last save attempt of a screen left behind. Drives [SavedStamp].
enum SaveStampKind { clean, dirty, saving, saved, queued, failed }

const _defaultFailure = 'Chưa lưu được. Kiểm tra mạng rồi bấm Lưu lại.';

/// Immutable snapshot: a kind plus the time or message that belongs to it.
class SaveStampState {
  final SaveStampKind kind;
  final DateTime? at;
  final String? message;

  /// A queued save that the outbox has since delivered ("Đã gửi lúc").
  final bool sent;

  const SaveStampState.clean() : this._(SaveStampKind.clean);
  const SaveStampState.dirty() : this._(SaveStampKind.dirty);
  const SaveStampState.saving() : this._(SaveStampKind.saving);
  const SaveStampState.saved(DateTime at, {bool sent = false})
    : this._(SaveStampKind.saved, at: at, sent: sent);
  const SaveStampState.queued(DateTime at)
    : this._(SaveStampKind.queued, at: at);
  const SaveStampState.failed([String? message])
    : this._(SaveStampKind.failed, message: message);
  const SaveStampState._(this.kind, {this.at, this.message, this.sent = false});

  bool get isDirty => kind == SaveStampKind.dirty;

  /// Nothing worth a line (a screen that was just opened).
  bool get isClean => kind == SaveStampKind.clean;

  /// 24 h phone-local clock, `HH:MM`.
  static String clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';

  /// The Vietnamese line, or null when there is nothing to say.
  String? get text {
    final t = at == null ? '' : clock(at!);
    switch (kind) {
      case SaveStampKind.clean:
        return null;
      case SaveStampKind.dirty:
        return 'Có thay đổi chưa lưu';
      case SaveStampKind.saving:
        return 'Đang lưu…';
      case SaveStampKind.saved:
        return sent ? 'Đã gửi lúc $t' : 'Đã lưu lúc $t';
      case SaveStampKind.queued:
        return 'Đã lưu trên máy lúc $t, sẽ gửi khi có mạng';
      case SaveStampKind.failed:
        final m = message?.trim();
        return m == null || m.isEmpty ? _defaultFailure : m;
    }
  }
}

/// Holds the current [SaveStampState]; the screen calls setState / notify
/// after each transition. The clock is injectable so tests are exact.
class SaveStampTracker {
  SaveStampTracker({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  SaveStampState state = const SaveStampState.clean();

  /// The person changed something: any earlier outcome is stale.
  void edit() => state = const SaveStampState.dirty();
  void saving() => state = const SaveStampState.saving();
  void saved() => state = SaveStampState.saved(_now());
  void queued() => state = SaveStampState.queued(_now());
  void failed([String? message]) => state = SaveStampState.failed(message);

  /// The outbox delivered what [queued] kept on the phone.
  void sent() {
    if (state.kind == SaveStampKind.queued) {
      state = SaveStampState.saved(_now(), sent: true);
    }
  }
}

/// One small line with an icon: success / warning / danger colour.
class SavedStamp extends StatelessWidget {
  const SavedStamp(this.state, {super.key});

  final SaveStampState state;

  @override
  Widget build(BuildContext context) {
    final text = state.text;
    if (text == null) return const SizedBox.shrink();
    final vd = context.vd;
    final (IconData icon, Color color) = switch (state.kind) {
      SaveStampKind.saved => (Icons.check_circle, vd.success),
      SaveStampKind.queued => (Icons.schedule, vd.warning),
      SaveStampKind.dirty => (Icons.edit_note, vd.warning),
      SaveStampKind.failed => (Icons.error_outline, vd.danger),
      _ => (Icons.sync, vd.inkMuted),
    };
    return Semantics(
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks "Bỏ thay đổi chưa lưu?"; true only when the person chose "Bỏ".
Future<bool> confirmDiscardChanges(BuildContext context) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Bỏ thay đổi chưa lưu?'),
      actions: [
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Ở lại'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Bỏ'),
        ),
      ],
    ),
  );
  return discard ?? false;
}

/// Wraps a screen: while [dirty], leaving asks [confirmDiscardChanges].
class UnsavedGuard extends StatelessWidget {
  const UnsavedGuard({super.key, required this.dirty, required this.child});

  final bool dirty;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await confirmDiscardChanges(context)) nav.pop();
      },
      child: child,
    );
  }
}
