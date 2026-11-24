// Firebase.initializeApp failed (the test harness has no Firebase either):
// the push service must not throw on first touch, and nothing may wait on
// it, so main() still reaches runApp and the splash moves on.
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/services/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'no Firebase: configure, init and the splash wait all go through',
    () async {
      final s = NotificationService.instance;
      s.configureEmsStudentDevice(register: (_) async {}, revoke: (_) async {});
      s.configureEmsTeacherDevice(register: (_) async {}, revoke: (_) async {});
      await s.init();
      await s.initialMessageReady.timeout(const Duration(milliseconds: 100));
      expect(s.consumePendingInitialMessageRoute(), isNull);
      // Sign-out's device revoke must not hang or throw either.
      await s.unregisterToken('gv_test').timeout(const Duration(seconds: 1));
    },
  );
}
