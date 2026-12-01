# Weekend release: test checklist and forced update

For the build after 6.0.11 (1) / 108: the 11-24 audit fixes in 6.0.11 plus
branch `claude/ux-1201-staff-teacher`. One sitting per role, on the iOS
simulator and the Android emulator first, then one real phone. Each line is
"do this → expect that". Use test accounts only.

## Student
- Đổi mật khẩu (also the forced change at first sign-in) → "Đổi mật khẩu thành công" and the app stays signed in.
- Home after midnight Vietnam time, or reopened next morning → "Lịch học hôm nay" is today's list, never yesterday's.
- Home at the largest text size → the news card's unread badge and the bottom bar labels stay inside their boxes.
- Đăng ký môn → a class the student is already in says "Đã xếp lớp".

## Teacher
- Lịch → a class card → Điểm danh opens the roster, also for a class whose time was moved on Viva.
- Roster → Có / Vắng / Khác are large and easy to hit; Lưu → saved.
- Roster with no internet → mark, Lưu → "N chờ gửi"; reconnect → it sends.
- Teaching report after attendance → "Đã dạy đủ N tiết" sends; "Buổi học nghỉ" asks "Báo buổi học này nghỉ?"; Thôi sends nothing.
- A report made offline, then Đăng xuất → the app asks "Còn N mục chưa gửi" first.
- Lớp học, Lịch dạy, Lịch thi, Thông tin cá nhân → the back arrow is easy to tap; class cards show the subject, no "Học bù ·" prefix.
- Tin nhắn → open a thread, pull down → new replies appear; an empty thread says "Chưa có tin nhắn nào."
- Home → pull down → refreshes.

## Staff and office
- Hôm nay with no internet → "Chưa tải được số liệu. Kéo xuống để thử lại."; reconnect and pull → numbers appear.
- Việc của tôi → the last card is not hidden under "Giao việc"; late work reads "… · quá hạn".
- A piece of work → after Duyệt, Mức độ hoàn thành is asked; "Giao một phần" shows only for Triển khai trial accounts.
- Gửi thông báo → "Dòng lịch" appears only for someone who chairs a line; a resend after a timeout rings once.
- Thông báo (bell) → a "Câu trả lời chờ duyệt" bell opens the Sinh viên page.
- Home at the largest text size → tiles keep their size and nothing spills out.
- A 10 MB attachment on slow Wi-Fi → the progress bar finishes; no "Kiểm tra mạng" at 60 seconds.
- App closed, tap a push → that screen opens (real phone only).

## Nhóm head
- A group you head → Thành viên → "Thêm người vào nhóm" → people already in are not listed; add two → they appear.
- Bỏ khỏi nhóm on an ordinary member → asks first, then removes; heads have no remove button.
- Signed in as an ordinary member → no add or remove buttons.
- An ordinary account's group already at its limit → the server's sentence names the limit and whom to ask.
- An account in no group → the Nhóm page explains instead of a blank page.

## Forced update (server, owner's word, outside school hours)
1. Wait until both stores serve the new build (App Store live, Play open testing).
2. Set the real App Store link: `APP_IOS_URL` is still the `…/id0` placeholder.
3. Force by version name: `APP_MIN_VERSION=<the new version>`.
4. Never set `APP_IOS_MIN_BUILD` to 2–5: iOS build numbers restart per version, so it locks out every 6.0.10 (1) and 6.0.11 (1) iPhone.
5. Point the /taiapp/ buttons at the new builds (`scripts/ops/taiapp/links.json`, `deploy-page.sh`).
6. Check `GET /api/app/min-version`: the new `min_version` and the real iOS link.
