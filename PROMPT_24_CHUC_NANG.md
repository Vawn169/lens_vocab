# Nhiệm vụ: làm 24 chức năng cho app LensVocab

Bạn đang làm trong project Flutter `D:\DevMobile\lens_vocab`. Đây là đồ án môn Lập trình di động: **app học từ vựng qua nhận diện đồ vật**. Người dùng chụp một đồ vật bằng camera, app hiện tên đồ vật bằng các ngôn ngữ người dùng chọn, sau đó họ lưu từ và ôn tập.

Hiện app mới có **khung giao diện, dùng dữ liệu mẫu**. Nhiệm vụ của bạn là làm cho 24 chức năng bên dưới chạy thật.

## 1. Quy tắc bắt buộc

- Trả lời bằng **tiếng Việt**, ngắn gọn, dễ hiểu. Không bịa số liệu. Chưa kiểm tra thì nói rõ là chưa kiểm tra.
- **Làm theo từng giai đoạn** (mục 5). Hết mỗi giai đoạn thì **dừng lại, báo cáo và chờ tôi gõ "tiếp"**. Không tự làm luôn giai đoạn sau.
- Sau mỗi giai đoạn chạy `flutter analyze` và `flutter test`. Báo **đúng** kết quả, kể cả khi có lỗi. Mỗi chức năng mới có ít nhất 1 test.
- Flutter 3.50 trên máy tôi dùng `import 'package:material_ui/material_ui.dart';`. **Không** đổi sang `package:flutter/material.dart`. `package:flutter/services.dart` thì vẫn dùng được.
- **Thư viện mới phải được tôi duyệt trước khi cài.** Mỗi thư viện ghi đủ: tên, phiên bản (xem trên pub.dev), giấy phép, lý do chọn, có chạy được với Flutter 3.50 / Dart 3.14 không. Ưu tiên thư viện chính chủ (flutter.dev, google_mlkit_*), không dùng thư viện bị bỏ rơi.
- Máy tôi **ít RAM**:
  - Chỉ build APK hoặc bật máy ảo khi tôi yêu cầu.
  - Build xong thì tắt Gradle (`cd android && gradlew --stop`) rồi mới bật máy ảo.
  - Thử xong thì tắt máy ảo.
- **Không** commit, push hay đăng app khi tôi chưa yêu cầu. Commit không thêm dòng `Co-Authored-By` hay nhắc tới Claude.
- **Không** đọc hay in file `.env`, mật khẩu, token, khóa ký. Không tạo khóa ký release.
- App chạy **offline** là chính: nhận diện trên máy, dữ liệu lưu trên máy. Không gửi ảnh người dùng lên server.
- Giữ phong cách giao diện đang có:
  - Màu nằm trong `Brand`, file `lib/app.dart`.
  - Widget dùng chung nằm trong `lib/widgets/common.dart`.
  - Chữ hiển thị trên giao diện bằng tiếng Việt.
- Không xóa màn hình hay test đang có, trừ khi cần thay bằng bản thật. Nếu phải thay thì nói rõ.

## 2. Hiện trạng code

- `lib/data/mock_data.dart`: `Language` (7 ngôn ngữ en, ja, ko, zh, fr, de, es), `Term(text, reading)`, `Word`, và `mockWords` gồm 8 đồ vật (dùng emoji thay ảnh).
- `lib/state/app_state.dart`: `AppState` (ChangeNotifier) cùng `AppScope` (InheritedNotifier). Dữ liệu chỉ nằm trong bộ nhớ, tắt app là mất.
- `lib/screens/`:
  - `onboarding`, `language`, `home_shell` (4 tab: Quét, Sổ từ, Ôn tập, Cá nhân);
  - `scan` (camera giả), `result`, `notebook`, `word_detail`, `quiz`, `profile`.
- Nút nào chưa làm thì đang gọi `comingSoon(context, '...')`. Đó là các chỗ cần thay bằng chức năng thật.
- Icon adaptive đã xong trong `android/app/src/main/res`. **Không sửa icon.**

## 3. Danh sách 24 chức năng

**A. Nhận diện**
1. Chụp ảnh bằng camera thật, xem trước (preview) trong khung ngắm của màn Quét.
2. Nhận diện đồ vật **trên máy** bằng ML Kit Image Labeling.
3. Chọn ảnh có sẵn trong thư viện để nhận diện.
4. Hiện 3–5 kết quả có độ tin cậy cao nhất. Người dùng chọn lại được khi máy đoán sai (mục "Không đúng? Chọn tên khác").
5. Bật/tắt đèn flash, đổi camera trước/sau.
6. Chế độ quét liên tục: rê camera là hiện nhãn trực tiếp, không cần bấm chụp. Có công tắc bật/tắt chế độ này.
7. Quét chữ trên đồ vật (nhãn, bao bì) bằng ML Kit Text Recognition, rồi dịch sang ngôn ngữ đang chọn.

**B. Ngôn ngữ và phát âm**

8. Chọn nhiều ngôn ngữ học, lưu lại khi tắt app (đã có giao diện).
9. Hiện tên đồ vật bằng các ngôn ngữ đã chọn, kèm phiên âm. Lấy từ **bộ từ điển offline** (xem mục 4).
10. Phát âm tên đồ vật bằng Text-to-Speech, đúng giọng từng ngôn ngữ. Có tùy chọn "Tự động đọc".
11. Luyện nói: người dùng đọc theo, app nhận giọng nói (speech-to-text) và báo đúng hay chưa đúng.
12. Câu ví dụ cho từng từ.

**C. Sổ từ**

13. Lưu từ **kèm ảnh đã chụp** vào cơ sở dữ liệu trên máy. Tắt app mở lại vẫn còn.
14. Tìm kiếm, lọc Đã thuộc / Chưa thuộc (đã có, chuyển sang dùng dữ liệu thật).
15. Phân loại theo chủ đề (Nhà bếp, Phòng học, Đồ điện tử, Đồ ăn, Nội thất, …), lọc được theo chủ đề.
16. Lịch sử các lần quét (kể cả từ chưa lưu), xóa được lịch sử.
17. Xuất sổ từ ra file CSV, hoặc chia sẻ qua các app khác.

**D. Ôn tập**

18. Đố vui: nhìn ảnh, chọn tên đúng (đã có, chuyển sang dữ liệu thật và dùng ảnh người dùng chụp).
19. Thẻ lật (flashcard): mặt trước là ảnh, mặt sau là tên các ngôn ngữ. Có nút Nhớ / Chưa nhớ.
20. Lặp lại ngắt quãng (spaced repetition, ví dụ thuật toán SM-2 hoặc hộp Leitner): từ trả lời sai được hỏi lại sớm hơn.
21. Chuỗi ngày học tính từ dữ liệu thật, cộng thêm thông báo nhắc học mỗi ngày (người dùng chọn giờ nhắc).
22. Thử thách "săn đồ vật": app đưa ra 5 đồ vật cần tìm, người dùng chụp đúng thì được tính điểm.

**E. Cá nhân và cài đặt**

23. Thống kê: số từ học theo ngày (7 ngày gần nhất), theo ngôn ngữ, tỉ lệ trả lời đúng.
24. Cài đặt lưu được khi tắt app: chế độ tối, tự đọc, giờ nhắc học. Thêm nút xóa toàn bộ dữ liệu, có hỏi xác nhận trước.

## 4. Lưu ý về dữ liệu từ điển (quan trọng)

- ML Kit Image Labeling **chỉ trả nhãn tiếng Anh**. Vì vậy cần một file `assets/data/tu_dien.json`:
  - **Khóa** là nhãn tiếng Anh của ML Kit.
  - **Giá trị** gồm: tiếng Việt, 7 ngôn ngữ (kèm phiên âm cho ja, ko, zh, en), chủ đề, emoji, câu ví dụ.
- Bắt đầu với khoảng **100 đồ vật thường gặp** trong danh sách nhãn của ML Kit. Nhãn nào không có trong từ điển thì vẫn hiện tên tiếng Anh, kèm dòng "chưa có bản dịch".
- Bản dịch do bạn (AI) soạn thì **ghi rõ trong báo cáo** để nhóm tôi kiểm tra lại. Không được nói là đã kiểm chứng.
- Nếu muốn dịch nhãn ngoài từ điển bằng ML Kit Translation (tải gói ngôn ngữ về máy), hãy đề xuất riêng để tôi duyệt.

## 5. Các giai đoạn (dừng chờ tôi sau mỗi giai đoạn)

- **Giai đoạn 0: Khảo sát và đề xuất. Chưa sửa code.**
  - Đọc code hiện tại.
  - Lập bảng thư viện cần dùng, theo đúng mẫu ở mục 1.
  - Ghi các thay đổi Android: quyền CAMERA, RECORD_AUDIO, POST_NOTIFICATIONS, và `minSdk` mà các thư viện yêu cầu.
  - Đưa ra cấu trúc database, thiết kế file `tu_dien.json`.
  - Chờ tôi duyệt.
- **Giai đoạn 1: Nền dữ liệu.**
  - Database trên máy, model thật thay cho `mock_data`, tạo `tu_dien.json`.
  - Làm chức năng 8, 13, 14, 16, 24.
  - Dữ liệu mẫu cũ chỉ giữ lại cho test.
- **Giai đoạn 2: Camera và nhận diện.** Chức năng 1, 2, 3, 4, 5, 9, 12.
- **Giai đoạn 3: Âm thanh.** Chức năng 10, 11.
- **Giai đoạn 4: Sổ từ nâng cao.** Chức năng 15, 17.
- **Giai đoạn 5: Ôn tập.** Chức năng 18, 19, 20, 21, 22.
- **Giai đoạn 6: Nâng cao.** Chức năng 6, 7, 23.

**Báo cáo cuối mỗi giai đoạn** gồm:
- Chức năng nào xong, chức năng nào chưa.
- File đã sửa hoặc tạo mới.
- Kết quả `flutter analyze` và `flutter test`, ghi đúng số test đạt / không đạt.
- Những gì **chỉ chạy được trên máy thật hoặc máy ảo** (camera, ML Kit, giọng nói, thông báo) và chưa được kiểm tra.
- Việc tôi cần tự thử bằng tay.
