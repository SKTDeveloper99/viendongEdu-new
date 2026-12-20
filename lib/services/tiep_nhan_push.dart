import 'package:flutter/foundation.dart';

/// Bumped whenever a Tiếp nhận push arrives in the foreground, so an open
/// staff screen can refresh its list.
final ValueNotifier<int> tiepNhanPushTick = ValueNotifier<int>(0);

/// True for a push the server marks as a staff Tiếp nhận message. Data fields
/// only; titles never decide.
bool isTiepNhanStaffPush(Map<String, dynamic> data) =>
    data['category'] == 'tiep_nhan' || data['route'] == 'tiep-nhan';
