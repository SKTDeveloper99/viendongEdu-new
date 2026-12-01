import 'package:flutter/material.dart';

import '../teacher_home_view_model.dart';
import '../../../components/next_up_card.dart';
import '../next_up.dart';
import 'home_header.dart';
import 'menu_grid.dart';
import 'my_day_card.dart';
import 'schedule_section.dart';
import 'week_strip.dart';

/// Home tab: header, today's schedule, my-day card and the menu tiles.
class HomeTab extends StatelessWidget {
  final TeacherHomeViewModel vm;
  final bool scheduleExpanded;
  final VoidCallback onToggleExpanded;
  final VoidCallback onBell;
  const HomeTab({
    super.key,
    required this.vm,
    required this.scheduleExpanded,
    required this.onToggleExpanded,
    required this.onBell,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        HomeHeader(
          now: vm.now,
          name: vm.displayName,
          code: vm.teacherCode,
          isCoHuu: vm.profile?.isCoHuu == true,
          unreadCount: vm.unreadCount,
          onBell: onBell,
        ),
        if (vm.unreadFailed)
          TextButton(
            onPressed: vm.loadUnreadCount,
            child: const Text('Chưa cập nhật được thông báo. Thử lại'),
          ),
        Expanded(
          // Pull down to reload today's classes and the bell count (the
          // home also reloads on a return to the app).
          child: RefreshIndicator(
            onRefresh: () =>
                Future.wait([vm.loadOverview(), vm.loadUnreadCount()]),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!vm.scheduleLoading &&
                      !vm.scheduleFailed &&
                      !vm.todayListIsOtherDay)
                    NextUpCard(
                      state: vm.upNext,
                      emptyText: teacherNextUpEmpty,
                      showClassCode: true,
                      onAttendance: () =>
                          Navigator.pushNamed(context, '/ems_attendance_gv'),
                    ),
                  WeekStrip(
                    today: vm.today,
                    selected: vm.selectedDay,
                    dotStartsFor: vm.dotStartsFor,
                    onSelect: vm.selectDay,
                  ),
                  ScheduleSection(
                    now: vm.now,
                    day: vm.viewingToday ? null : vm.selectedDay,
                    classes: vm.shownClasses,
                    loading: vm.shownLoading,
                    failed: vm.shownFailed,
                    expanded: scheduleExpanded,
                    staleAt: vm.viewingToday ? vm.scheduleStaleAt : null,
                    oldDay: vm.viewingToday && vm.todayListIsOtherDay
                        ? vm.todayListDay
                        : null,
                    onToggle: onToggleExpanded,
                    onRetry: vm.viewingToday
                        ? vm.loadOverview
                        : vm.reloadSelectedDay,
                  ),
                  const MyDayCard(),
                  const MenuGrid(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
