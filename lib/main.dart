import 'components/status_bar_icons.dart';
import 'core/app_route_observer.dart';
import 'features/gate/gate_host.dart';
import 'features/work/my_work_screen.dart';
import 'features/work/piece_screen.dart';
import 'features/work_home/work_home_screen.dart';
import 'features/nhom/nhom_screens.dart';
import 'features/bell/bell_screen.dart';
import 'features/notices/notice_screens.dart';
import 'services/crm_session_guard.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'firebase_options.dart';
import 'services/notification_service.dart';
import 'services/app_session.dart';
import 'services/app_update_gate.dart';
import 'services/ems_upload.dart';
import 'services/theme_controller.dart';
import 'theme/vd_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'features/student_home/student_home_screen.dart';
import 'screens/schedule_screen.dart';
import 'features/student_exam/student_exam_screen.dart';
import 'screens/tuition_screen.dart';
import 'features/grades/grades_screen.dart';
import 'features/classes/classes_screen.dart';
import 'features/lephi/lephi_screen.dart';
import 'features/teacher_students/teacher_students_screen.dart';
import 'screens/gv_schedule_screen.dart';
import 'screens/gv_lophoc_screen.dart';
import 'features/crm_web/crm_web_routes.dart';
import 'features/exam_list/exam_list_screen.dart';
import 'screens/gv_lichthi_screen.dart';
import 'features/class_manager/class_manager_screen.dart';
import 'features/teacher_conversations/conversation_inbox_screen.dart';
import 'screens/capbu_screen.dart';
import 'features/change_password/change_password_screen.dart';
import 'features/chat_board/chat_board_thread_screen.dart';
import 'screens/registration_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/student_board_screen.dart';
import 'features/student_support/support_request_screen.dart';
import 'features/tiep_nhan/tiep_nhan_list_screen.dart';
import 'features/tiep_nhan/tiep_nhan_open_screen.dart';
import 'features/tiep_nhan_staff/tiep_nhan_staff_screen.dart';
import 'features/teacher_attendance/teacher_attendance_screen.dart';
import 'screens/ems_attendance_student_screen.dart';
import 'screens/profile_edit_screen.dart';
import 'screens/teacher_my_day_screen.dart';
import 'screens/student_questions_screen.dart';
import 'core/remote/app_remote_config.dart';
import 'features/infinite/infinite_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The forced-update check goes out now, alongside the start-up below.
  AppUpdateGate.prefetch();

  // Firebase phải xong trước khi dùng FCM, nhưng không được để lỗi mạng
  // làm app trắng màn hình — nếu lỗi thì vẫn chạy app, chỉ mất notification
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('[Firebase] init failed: $e');
  }
  await AppRemoteConfig.init();
  // Crashlytics: crash reports only. PRIVACY (users include minors): never call
  // setUserIdentifier or log MSSV, names, phone, tokens or request bodies.
  try {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
      !kDebugMode,
    );
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (e) {
    debugPrint('[Crashlytics] init failed: $e');
  }
  // Phiên chạy thử: token EMS nạp thẳng lúc build, không phải dán tay.
  //
  // Dán tay qua ô nhập là nguồn của mọi rắc rối trong buổi thử đầu: clipboard
  // của máy giả lập đồng bộ với clipboard của máy Mac nên bị ghi đè, và ô nhập
  // giữ focus khi rời màn hình gây crash. Nạp bằng --dart-define thì không có
  // gì để dán, không có ô nhập, không có gì hỏng.
  //
  // kDebugMode là hằng số biên dịch: ở bản release nhánh này bị cắt bỏ hoàn
  // toàn, và giá trị --dart-define cũng không được truyền vào bản phát hành.
  if (kDebugMode) {
    const baked = String.fromEnvironment('EMS_DEBUG_TOKEN');
    if (baked.isNotEmpty) {
      AppSession.instance.emsToken = baked;
      AppSession.instance.emsDenied = false;
      debugPrint('[EMS] phiên chạy thử: đã nạp token từ --dart-define');
    }
  }

  installCrmSessionGuard(navigatorKey);
  setNotificationNavigatorKey(navigatorKey);
  NotificationService.instance.configureEmsStudentDevice(
    register: AppSession.instance.registerStudentDeviceToken,
    revoke: AppSession.instance.revokeStudentDeviceToken,
  );
  NotificationService.instance.configureEmsTeacherDevice(
    register: AppSession.instance.registerTeacherDeviceToken,
    revoke: AppSession.instance.revokeTeacherDeviceToken,
  );

  EmsUpload.registerSignOutPurge();

  // Nạp lựa chọn Sáng/Tối đã lưu (mặc định Sáng; lỗi đọc → Sáng).
  await ThemeController.instance.load();

  // Vẽ giao diện TRƯỚC. Không await notification init ở đây:
  // requestPermission chờ người dùng bấm nút, sẽ treo màn hình trắng.
  runApp(const MyApp());

  unawaited(NotificationService.instance.init());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance,
      builder: (context, themeMode, _) => _buildApp(themeMode),
    );
  }

  Widget _buildApp(ThemeMode themeMode) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      navigatorObservers: [appRouteObserver],
      // The server's gate ("Việc phải làm trước") sits above every route.
      builder: (context, child) => GateHost(
        navigatorKey: navigatorKey,
        child: child ?? const SizedBox.shrink(),
      ),
      title: 'ViendongEdu',
      theme: VdTheme.light(),
      darkTheme: VdTheme.dark(),
      themeMode: themeMode,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi', 'VN'), Locale('en', 'US')],
      locale: const Locale('vi', 'VN'),
      initialRoute: '/',
      // Debug only: --dart-define=INFINITE_DEMO=true opens the game alone
      // (demo on a simulator without a student password).
      onGenerateInitialRoutes:
          kDebugMode && const bool.fromEnvironment('INFINITE_DEMO')
          ? (_) => [MaterialPageRoute(builder: (_) => const InfiniteScreen())]
          : null,
      routes: {
        '/': (context) => const SplashScreen(),
        '/login': (context) =>
            StatusBarIcons.onPage(context, child: const LoginScreen()),
        '/home': (context) => const HomeScreen(),
        '/schedule': (context) => const ScheduleScreen(),
        '/exam': (context) => const ExamScreen(),
        '/tuition': (context) => const TuitionScreen(),
        '/grades': (context) => const GradesScreen(),
        '/classes': (context) => const ClassesScreen(),
        '/lephi': (context) => const LePhiScreen(),
        // Overlord slice: one home for teachers, office accounts and both.
        '/gv_home': (context) => const WorkHomeScreen(),
        // Overlord slice: office accounts (no teacher profile).
        '/staff_home': (context) => const WorkHomeScreen(),
        '/work': (context) => const MyWorkScreen(),
        '/gv_schedule': (context) => const GvScheduleScreen(),
        '/gv_lophoc': (context) => const GvLopHocScreen(),
        '/gv_lichthi': (context) => const GvLichThiScreen(),
        '/gv_quanly_lop': (context) => const GvQuanLyLopScreen(),
        '/teacher_my_day': (context) => const TeacherMyDayScreen(),
        '/gv_sinh_vien': (context) => const TeacherStudentsScreen(),
        '/gv_danh_sach_thi': (context) => const ExamListScreen(),
        '/capbu': (context) => const CapBuScreen(),
        '/change_password': (context) => const ChangePasswordScreen(),
        '/registration': (context) => const RegistrationScreen(),
        // Danh sách thông báo CRM — CHỈ giảng viên (xem
        // `notifications_screen.dart`). Học viên dùng '/student_board'.
        '/notifications': (context) => const NotificationsScreen(),
        // Bảng tin — thông tin từ EMS, đọc trực tiếp (kéo/pull), không qua
        // chuông đẩy (push) nào.
        '/student_board': (context) => const StudentBoardScreen(),
        '/tiep_nhan': (context) => const TiepNhanListScreen(),
        '/tiep_nhan_staff': (context) => const TiepNhanStaffScreen(),
        '/student_questions': (context) => const StudentQuestionsScreen(),
        // Điểm danh EMS — EMS là nguồn dữ liệu điểm danh chính thức.
        '/ems_attendance_gv': (context) => const EmsAttendanceTeacherScreen(),
        '/ems_attendance_hv': (context) => const EmsAttendanceStudentScreen(),
        '/profile_edit': (context) => const ProfileEditScreen(),
        '/teacher_conversations': (context) =>
            const TeacherConversationsScreen(),
      },
      // Push deep link: '/teacher_conversations/<id>' opens that thread.
      onGenerateRoute: (settings) {
        final crm = crmPageRoute(settings);
        if (crm != null) return crm;
        // Overlord slice: push taps open the item natively.
        final n = settings.name ?? '';
        if (n.startsWith('/tiep_nhan/')) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) =>
                TiepNhanOpenScreen(ticketId: n.substring('/tiep_nhan/'.length)),
          );
        }
        if (n.startsWith('/student_questions/')) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => StudentQuestionsScreen(
              openThreadId: n.substring('/student_questions/'.length),
            ),
          );
        }
        if (n.startsWith('/student_support/')) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => SupportRequestScreen(
              requestId: n.substring('/student_support/'.length),
            ),
          );
        }
        if (n.startsWith('/chat_board/')) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => ChatBoardThreadScreen(
              conversationId: n.substring('/chat_board/'.length),
            ),
          );
        }
        if (n == '/tiep_nhan_staff/phieu') {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const TiepNhanStaffScreen(initialTab: 1),
          );
        }
        if (n.startsWith('/piece/')) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => PieceScreen(taskId: n.substring('/piece/'.length)),
          );
        }
        if (n.startsWith('/group/')) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => NhomScreen(
              spaceId: n.substring('/group/'.length),
              name: 'Nhóm',
            ),
          );
        }
        if (n.startsWith('/notice/')) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) =>
                NoticeDetailScreen(id: n.substring('/notice/'.length)),
          );
        }
        if (n == '/bell') {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const BellScreen(),
          );
        }
        const prefix = '/teacher_conversations/';
        final name = settings.name ?? '';
        if (!name.startsWith(prefix)) return null;
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => TeacherConversationsScreen(
            openThreadId: name.substring(prefix.length),
          ),
        );
      },
    );
  }
}
