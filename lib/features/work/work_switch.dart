import 'package:flutter/foundation.dart';

/// The server's switch for the phone's Công việc Build 2 (`switches.work_v2`
/// in `GET /auth/app/me`, env PHONE_WORK_V2). Off until the server turns it
/// on: every new tab, button and field of Build 2 is hidden meanwhile, and an
/// older server that sends no `switches` leaves it off.
abstract final class WorkSwitch {
  static final ValueNotifier<bool> v2 = ValueNotifier<bool>(false);

  /// Read the switch from an `/auth/app/me` answer.
  static void readMe(Map<String, dynamic> me) {
    final s = me['switches'];
    v2.value = s is Map && s['work_v2'] == true;
  }
}
