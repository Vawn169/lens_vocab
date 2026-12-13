# Nhiệm vụ: làm 34 chức năng cho app LensVocab

Bạn đang làm trong project Flutter `D:\DevMobile\lens_vocab`. Đây là đồ án môn Lập trình di động: **app học từ vựng qua nhận diện đồ vật**. Người dùng chụp một đồ vật bằng camera, app hiện tên đồ vật bằng các ngôn ngữ người dùng chọn, sau đó họ lưu từ và ôn tập.

> **Cập nhật 13/12/2026:** Giai đoạn 0–7b (chức năng 1–34) đã xong và đã commit (mới nhất `d986bb1`); GitHub mới có tới Giai đoạn 6. Mục 2 bên dưới mô tả hiện trạng **lúc bắt đầu**, không còn đúng; hãy đọc code hiện tại.
>
> **Việc tiếp theo là Giai đoạn 8** (mục 3.G và mục 5): 8a dọn chức năng trùng lặp (gộp 30 vào 18, bỏ chế độ xem song song của 32), rồi 8b–8c nhận diện thông minh hơn (35–39). Giai đoạn 8b–8c **chỉ làm sau khi tôi báo đã thử app trên điện thoại thật**.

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

## 2. Hiện trạng code (lúc bắt đầu, trước Giai đoạn 1; nay đã cũ)

- `lib/data/mock_data.dart`: `Language` (7 ngôn ngữ en, ja, ko, zh, fr, de, es), `Term(text, reading)`, `Word`, và `mockWords` gồm 8 đồ vật (dùng emoji thay ảnh).
- `lib/state/app_state.dart`: `AppState` (ChangeNotifier) cùng `AppScope` (InheritedNotifier). Dữ liệu chỉ nằm trong bộ nhớ, tắt app là mất.
- `lib/screens/`:
  - `onboarding`, `language`, `home_shell` (4 tab: Quét, Sổ từ, Ôn tập, Cá nhân);
  - `scan` (camera giả), `result`, `notebook`, `word_detail`, `quiz`, `profile`.
- Nút nào chưa làm thì đang gọi `comingSoon(context, '...')`. Đó là các chỗ cần thay bằng chức năng thật.
- Icon adaptive đã xong trong `android/app/src/main/res`. **Không sửa icon.**

## 3. Danh sách chức năng (1–34 đã xong; 30, 32 được dọn lại ở 8a; 35–39 cần làm)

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

**F. Mở rộng (Giai đoạn 7, thêm ngày 13/12/2026)**

25. Từ của ngày: mỗi ngày gợi ý 1 đồ vật trong từ điển mà người dùng chưa lưu; cố định trong ngày, đổi khi sang ngày mới. Hiện ở đầu tab Ôn tập (ảnh/emoji, tên tiếng Việt và ngôn ngữ học, nút loa, nút "Lưu vào sổ"); dùng làm nội dung thông báo nhắc học.
26. Yêu thích: nút ngôi sao ở Chi tiết từ và trên thẻ từ ở Sổ từ; thêm bộ lọc "Yêu thích", dùng chung được với các bộ lọc khác.
27. Ghi chú riêng: mỗi từ có ô ghi chú (câu tự đặt, mẹo nhớ), lưu vào database, hiện ở Chi tiết từ; ô tìm kiếm ở Sổ từ tìm được cả trong ghi chú.
28. Huy hiệu thành tích: tối thiểu 8 huy hiệu (ví dụ: lưu từ đầu tiên, lưu 10 / 50 từ, chuỗi 3 / 7 ngày, đố vui 10/10, săn đủ 5 món, học đủ 3 ngôn ngữ). Tính từ dữ liệu thật trong database. Có màn xem huy hiệu (đã đạt / chưa đạt kèm tiến độ), mở từ tab Cá nhân. Đạt huy hiệu mới thì hiện thông báo trong app.
29. Mục tiêu hằng ngày: người dùng đặt số lượt ôn mỗi ngày (5 / 10 / 20), lưu trong cài đặt. Tab Ôn tập có vòng tiến độ "x / mục tiêu"; đạt mục tiêu thì có lời chúc.
30. Đố nghe: app đọc tên đồ vật bằng TTS theo một ngôn ngữ học, người dùng chọn đúng ảnh trong 4 ảnh. Có nút nghe lại. Ghi vào bảng reviews với mode `listen`.
    - **[8a] Gộp vào chức năng 18 (Đố vui):** không còn là màn và mục riêng ở tab Ôn tập. Đố vui có lựa chọn dạng câu hỏi: "Nhìn ảnh chọn tên", "Nghe chọn ảnh", "Trộn cả hai" (mặc định Trộn). Giữ mode `listen` trong bảng reviews cho câu hỏi dạng nghe.
31. Ghép cặp: 5 ảnh và 5 tên (một ngôn ngữ học) xáo trộn, chạm ảnh rồi chạm tên để nối. Có đếm giờ, đếm số lần sai, lưu thời gian tốt nhất. Ghi vào reviews với mode `match`.
32. So sánh ngôn ngữ: ở Chi tiết từ có chế độ xem 7 ngôn ngữ song song, nút "Đọc lần lượt" phát âm từng ngôn ngữ nối tiếp nhau (dừng được).
    - **[8a] Bỏ chế độ xem "Song song"** và nút chuyển "Danh sách | Song song": danh sách ở Chi tiết từ đã hiện đủ 7 ngôn ngữ, hai cách xem là trùng nhau. **Giữ nút "Đọc lần lượt" / "Dừng"** đặt ngay trên danh sách, dòng đang đọc được tô sáng.
33. Sao lưu / khôi phục: xuất toàn bộ dữ liệu (sổ từ, lịch sử, ôn tập, cài đặt, kèm ảnh) ra 1 file, chia sẻ qua share_plus; nhập lại từ file khi đổi máy, có hỏi xác nhận vì sẽ ghi đè. Kiểm tra file hợp lệ, file hỏng thì báo lỗi rõ ràng, không làm mất dữ liệu đang có.
34. Chính sách quyền riêng tư: trang giải thích app dùng quyền gì (camera, micro, thông báo), ảnh và dữ liệu lưu ở đâu, khi nào cần mạng (tải gói dịch, nhận giọng nói qua mạng nếu người dùng chọn), cách xóa dữ liệu. Thay `comingSoon` ở mục "Quyền riêng tư" của tab Cá nhân. Nội dung phải đúng với code thật; quyền nào thư viện tự gộp vào manifest (INTERNET…) cũng phải nhắc tới.

**G. Nhận diện thông minh hơn (Giai đoạn 8b–8c, thêm ngày 13/12/2026)**

35. Gộp nhiều khung hình: ở chế độ quét liên tục, phân tích các khung hình trong khoảng 0,5–1 giây gần nhất (bỏ khung nhòe), lấy nhãn xuất hiện nhiều nhất làm kết quả, để kết quả không nhảy liên tục khi tay rung. Người dùng không phải chụp thêm.
36. Độ sắc nét: đo độ nét của ảnh (chụp, chọn từ thư viện và khung hình quét liên tục). **Độ tin cậy của ML Kit là tiêu chí chính**, độ nét chỉ là phụ (ảnh ít chi tiết như cốc trắng trên tường trắng vẫn có thể đo ra "mờ" dù chụp rõ):
    - ML Kit có nhãn đủ tin cậy → hiện kết quả; nếu ảnh mờ thì thêm dòng "Ảnh hơi mờ, kết quả có thể chưa chính xác".
    - Ảnh mờ **và** ML Kit không có nhãn đủ tin cậy → báo "Ảnh quá mờ, không nhận diện được. Hãy giữ máy yên rồi chụp lại".
    - Ảnh rõ nhưng ML Kit không có nhãn đủ tin cậy → báo "Không tìm được kết quả".
    - Ngưỡng đặt thành hằng số dễ chỉnh; ghi rõ trong báo cáo là cần chỉnh lại sau khi thử trên máy thật.
37. Nhiều đồ vật trong một ảnh (cần thư viện `google_mlkit_object_detection`, **phải hỏi tôi duyệt trước khi cài**):
    - Chỉ chạy **sau khi bấm chụp** (hoặc chọn ảnh từ thư viện), trên ảnh ở màn Kết quả. Không vẽ viền trực tiếp khi đang ngắm camera.
    - Object Detection tìm vị trí đồ vật (chế độ nhiều đồ vật, tối đa 5). Cắt từng vùng, đưa vào Image Labeling để lấy tên. **Chỉ giữ đồ vật có tên nằm trong từ điển**, đủ tin cậy, và không quá nhỏ.
    - Đồ vật **nổi bật nhất** (khung lớn và gần giữa ảnh, kết hợp độ tin cậy) được hiện ngay ở khung kết quả bên dưới.
    - **Viền xanh hiện quanh các đồ vật giữ lại trong khoảng 1 giây rồi mờ dần biến mất.** Không thêm dòng gợi ý nào.
    - Viền đã ẩn nhưng **vùng đồ vật vẫn bấm được**: bấm vào thì viền của đồ vật đó sáng lại và khung kết quả bên dưới đổi sang đồ vật đó (lưu, lịch sử, phát âm… áp dụng cho đồ vật đang chọn).
    - Ảnh chỉ có 1 đồ vật hoặc không tìm thấy khung nào thì chạy như hiện tại (gắn nhãn cả ảnh).
38. Bấm vào vùng bất kỳ: bấm vào chỗ trên ảnh không có đồ vật được khoanh → cắt vùng quanh chỗ bấm để nhận diện; không ra kết quả thì báo "Không nhận ra đồ vật ở đây". Không cần thư viện mới, làm trước chức năng 37.
39. Mở rộng từ điển: thêm khoảng 100 nhãn có sẵn trong danh sách 430 nhãn của ML Kit (`test/fixtures/mlkit_labels.txt`), gồm các chủ đề mới **Con người** (Crowd, Person, Baby, Smile, Selfie, Team, Hand, Hair, Beard…), **Cảnh vật** (Sky, Sunset, Beach, Lake, River, Mountain, Forest, Road, Bridge, Building, Stadium…), **Hoạt động** (Running, Dance, Concert, Party…) và các đồ vật thường gặp còn thiếu. Giữ đúng định dạng `tu_dien.json`, test đối chiếu khóa với danh sách nhãn. Bản dịch do AI soạn phải ghi rõ "chưa kiểm chứng" và liệt kê các từ nhóm cần soát kỹ.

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
- **Giai đoạn 7a: Mở rộng (dễ).** Chức năng 25, 26, 27, 28, 29, 34.
  - Thêm cột hoặc bảng mới thì nâng phiên bản database, có bước nâng cấp giữ nguyên dữ liệu cũ, có test kiểm tra việc nâng cấp.
- **Giai đoạn 7b: Mở rộng (trò chơi và sao lưu).** Chức năng 30, 31, 32, 33.
  - Chức năng 33 nếu cần chọn file để nhập (ví dụ `file_picker`) thì **dừng lại hỏi tôi duyệt thư viện trước**. Ưu tiên cách không cần thư viện mới nếu có.
- **Giai đoạn 8a: Dọn chức năng trùng lặp.** Gộp 30 vào 18, bỏ chế độ "Song song" của 32 (xem ghi chú [8a] ở mục 3.F).
  - Xóa code, màn hình và test chỉ còn phục vụ phần bị bỏ; test của phần còn giữ phải sửa cho đúng chứ không xóa. Báo cáo liệt kê rõ file và test nào bị xóa, vì sao.
  - Không đổi database; dữ liệu ôn tập cũ (mode `listen`) vẫn được tính.
  - Huy hiệu, thống kê, mục tiêu hằng ngày phải vẫn tính đúng sau khi gộp.
- **Giai đoạn 8b: Nhận diện chắc hơn (không cần thư viện mới).** Chức năng 39, 35, 36, 38. **Chỉ làm khi tôi báo đã thử app trên điện thoại thật.**
- **Giai đoạn 8c: Nhiều đồ vật.** Chức năng 37. Trước khi code, đưa thông tin `google_mlkit_object_detection` (phiên bản, giấy phép, dung lượng ước tính, chạy với Flutter 3.50) để tôi duyệt.
- Từ Giai đoạn 4 trở đi, cuối mỗi giai đoạn còn phải:
  - build thử `flutter build apk --debug` (không cài, không bật máy ảo), rồi tắt Gradle;
  - cập nhật `docs/kiem_thu_tren_may.md`;
  - commit cục bộ, **không push**.

**Báo cáo cuối mỗi giai đoạn** gồm:
- Chức năng nào xong, chức năng nào chưa.
- File đã sửa hoặc tạo mới.
- Kết quả `flutter analyze` và `flutter test`, ghi đúng số test đạt / không đạt.
- Những gì **chỉ chạy được trên máy thật hoặc máy ảo** (camera, ML Kit, giọng nói, thông báo) và chưa được kiểm tra.
- Việc tôi cần tự thử bằng tay.
