// A background attendance send the server refused is said on the badge and
// on that session's card, with the server's reason. Fixtures fictional.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/features/teacher_attendance/attendance_outbox.dart';
import 'package:viendongedu2_flutter/features/teacher_attendance/widgets/pending_send_badge.dart';
import 'package:viendongedu2_flutter/features/teacher_attendance/widgets/session_card.dart';
import 'package:viendongedu2_flutter/services/ems_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

Widget _app(Widget child) => MaterialApp(
  theme: VdTheme.light(),
  home: Scaffold(body: child),
);

void main() {
  testWidgets('badge: refused first, then the queue', (t) async {
    final box = AttendanceOutbox(isEligible: () => false);
    await t.pumpWidget(_app(PendingSendBadge(outbox: box)));
    expect(find.byType(Text), findsNothing);
    box.pendingCount.value = 2;
    await t.pump();
    expect(find.text('2 chờ gửi'), findsOneWidget);
    box.refused.value = {'k1': 'Không được phép.'};
    await t.pump();
    expect(find.text('1 bị từ chối · 2 chờ gửi'), findsOneWidget);
    box.pendingCount.value = 0;
    await t.pump();
    expect(find.text('1 bị từ chối'), findsOneWidget);
  });

  testWidgets('session card says why it was not sent', (t) async {
    await t.pumpWidget(
      _app(
        SessionCard(
          session: const EmsSession(
            sectionId: 's1',
            sectionCode: 'LOP-THU',
            sessionDate: '2026-11-24',
            sessionKey: 'k1',
          ),
          onTap: () {},
          refusedReason: 'Học viên đã quẹt cổng; cần nêu lý do.',
        ),
      ),
    );
    expect(
      find.text('Chưa gửi được: Học viên đã quẹt cổng; cần nêu lý do.'),
      findsOneWidget,
    );
  });
}
