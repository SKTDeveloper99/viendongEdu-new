import 'package:flutter/material.dart';

import '../../../screens/hv_profile_info_screen.dart';
import '../../student_papers/papers_screen.dart';
import '../../tiep_nhan/tiep_nhan_list_screen.dart';
import '../student_home_view_model.dart';
import 'profile_menu_card.dart';
import 'student_id_qr_card.dart';
import '../../../components/app_version_label.dart';
import '../../../components/theme_mode_sheet.dart';
import '../../../services/theme_controller.dart';
import '../../../theme/vd_tokens.dart';

/// "Cá nhân" tab: identity header, profile/password/logout menu, footer.
class ProfileTab extends StatelessWidget {
  final StudentHomeViewModel vm;
  final VoidCallback onLogout;
  const ProfileTab({super.key, required this.vm, required this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: context.vd.surface,
      child: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [context.vd.headerTop, context.vd.headerBottom],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: context.vd.onHeader.withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                    border: Border.all(color: context.vd.onHeader, width: 2.5),
                  ),
                  child: Icon(
                    Icons.person,
                    color: context.vd.onHeader,
                    size: 36,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vm.name,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: context.vd.onHeader,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        vm.mssv,
                        style: TextStyle(
                          fontSize: 14,
                          color: context.vd.onHeader.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Menu
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              child: Column(
                children: [
                  // Look-up QR of the MSSV; renders nothing for non-students
                  // or an empty ID.
                  if (vm.isStudent && StudentIdQrCard.hasId(vm.studentId)) ...[
                    StudentIdQrCard(
                      name: vm.name,
                      studentId: vm.studentId,
                      isStudent: vm.isStudent,
                    ),
                    const SizedBox(height: 10),
                  ],
                  ProfileMenuCard(
                    icon: Icons.person_outline,
                    label: 'Thông tin cá nhân',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const HvProfileInfoScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Giấy tờ trường yêu cầu (CRM LAW S-57, đề xuất).
                  ProfileMenuCard(
                    key: const Key('profile-papers'),
                    icon: Icons.upload_file_outlined,
                    label: 'Nộp hồ sơ',
                    subtitle: 'Gửi ảnh, giấy tờ trường yêu cầu',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const StudentPapersScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ProfileMenuCard(
                    key: const Key('profile-tiep-nhan'),
                    icon: Icons.handshake_outlined,
                    label: 'Phiếu tiếp nhận',
                    subtitle: 'Các lần bạn được thầy cô, phòng ban tiếp',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TiepNhanListScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ProfileMenuCard(
                    icon: Icons.lock_outline,
                    label: 'Đổi mật khẩu',
                    onTap: () =>
                        Navigator.pushNamed(context, '/change_password'),
                  ),
                  const SizedBox(height: 10),
                  // Giao diện Sáng/Tối/Theo máy — mặc định Sáng.
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: ThemeController.instance,
                    builder: (_, mode, _) => ProfileMenuCard(
                      icon: Icons.brightness_6_outlined,
                      label: 'Giao diện',
                      subtitle: ThemeController.label(mode),
                      onTap: () => showThemeModeSheet(context),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ProfileMenuCard(
                    icon: Icons.logout,
                    label: 'Đăng xuất',
                    color: context.vd.danger,
                    onTap: onLogout,
                  ),
                ],
              ),
            ),
          ),

          // Footer
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            child: Column(
              children: [
                const AppVersionLabel(),
                SizedBox(height: 2),
                Text(
                  'Thuộc bản quyền Cao đẳng Viễn Đông',
                  style: TextStyle(fontSize: 12, color: context.vd.inkMuted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
