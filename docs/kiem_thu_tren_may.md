# Kiểm thử trên máy thật

Danh sách gộp từ các giai đoạn. Mỗi giai đoạn sẽ bổ sung thêm vào file này. Đến khi xong hết các giai đoạn, anh/chị thử một lượt theo danh sách.

Tất cả các mục dưới đây **chưa được kiểm tra**. Trong `flutter test`, camera, ML Kit, giọng đọc, nhận giọng nói và chia sẻ file đều chạy bằng bản giả.

## Chuẩn bị

- Cài bản debug: `flutter build apk --debug`, rồi cài file `build/app/outputs/flutter-apk/app-debug.apk`.
- Nên dùng một máy Android 13 trở lên để thử nhận giọng nói chạy hẳn trên máy. Nếu có thêm một máy Android cũ hơn thì càng tốt.
- Chuẩn bị vài đồ vật thật: cốc, ghế, ti vi, chậu cây, điện thoại.

---

## Giai đoạn 1: Nền dữ liệu (CN 8, 13, 14, 16, 24)

### Chỉ kiểm tra được trên máy thật

- [ ] SQLite thật trên Android. Test chạy bằng bản ffi trên Windows: cùng câu lệnh SQL nhưng khác môi trường.
- [ ] Thư mục ảnh do `path_provider` cấp trên Android.
- [ ] Thời gian mở app. Từ điển (65 KB) và database được nạp xong trước khi vẽ giao diện; thời gian khởi động chưa được đo.

### Việc cần tự thử

1. [ ] Lần đầu mở app, qua màn giới thiệu và chọn thêm Tiếng Pháp. Tắt hẳn app rồi mở lại. Kết quả đúng: vào thẳng màn Quét và vẫn thấy nhãn FR.
2. [ ] Chụp vài lần, lưu 1–2 từ, bật chế độ tối, đặt giờ nhắc. Tắt app rồi mở lại. Kết quả đúng: mọi thứ vẫn còn nguyên.
3. [ ] Mở Lịch sử, vuốt xóa một mục, rồi xóa toàn bộ. Kết quả đúng: các từ đã lưu trong Sổ từ vẫn còn.
4. [ ] Vào Cá nhân và chọn "Xóa toàn bộ dữ liệu":
   - Bấm Hủy: không mất dữ liệu gì.
   - Bấm "Xóa hết": app quay về màn giới thiệu.

## Giai đoạn 2: Camera và nhận diện (CN 1, 2, 3, 4, 5, 9, 12)

### Chỉ kiểm tra được trên máy thật

- [ ] Xem trước camera có bị méo hoặc xoay sai không. Chụp được không. Đèn flash và nút đổi camera có hoạt động không.
- [ ] Hộp thoại xin quyền camera, và trường hợp từ chối hai lần rồi bấm "Mở Cài đặt".
- [ ] ML Kit trả nhãn gì cho đồ vật thật, nhận diện mất bao lâu, app nặng thêm bao nhiêu.
- [ ] Photo Picker của image_picker.
- [ ] Ảnh chụp có đúng chiều xoay không, cả ở màn Kết quả lẫn khi đưa vào ML Kit.

### Việc cần tự thử

1. [ ] Mở app lần đầu và chọn "Không cho phép" quyền camera. Kết quả đúng: hiện màn hướng dẫn, app không crash. Tiếp theo bấm "Mở Cài đặt", cấp quyền rồi quay lại app. Kết quả đúng: camera tự mở.
2. [ ] Chụp cốc, ghế, ti vi, chậu cây. Kết quả đúng: tên nhận ra hợp lý, kèm 3–5 gợi ý có %.
3. [ ] Chọn một gợi ý khác rồi mở Lịch sử. Kết quả đúng: tên và % khớp với gợi ý vừa chọn.
4. [ ] Bật rồi tắt flash. Đổi sang camera trước. Kết quả đúng: nút flash bị khóa.
5. [ ] Chọn một ảnh trong thư viện để nhận diện.
6. [ ] Lưu một từ, rồi chụp lại cùng đồ vật đó. Kết quả đúng: ảnh trong sổ vẫn là ảnh cũ. Bấm "Dùng ảnh này cho sổ từ". Kết quả đúng: ảnh trong sổ đổi sang ảnh mới.
7. [ ] Chuyển sang tab Sổ từ, hoặc thoát ra màn hình chính. Kết quả đúng: đèn báo camera của máy tắt.

## Giai đoạn 3: Phát âm và luyện nói (CN 10, 11)

### Chỉ kiểm tra được trên máy thật

- [ ] Giọng đọc thật của từng ngôn ngữ, và app có nhận ra đúng khi máy thiếu giọng ja/ko/zh không. Điều này phụ thuộc vào kết quả engine Google TTS trả về.
- [ ] Nút "Mở cài đặt giọng đọc" mở tới trang nào: cài đặt giọng đọc, cài dữ liệu giọng nói, hay Cài đặt chung. Kết quả tùy hãng điện thoại.
- [ ] Nhận giọng nói trên máy:
  - Từ Android 13 trở lên mới có bộ nhận diện chạy hẳn trên máy.
  - Máy cũ hơn chỉ là "ưu tiên offline".
  - Cần thử xem khi thiếu gói offline thì máy trả mã lỗi gì.
- [ ] Hộp thoại xin quyền micro, và trường hợp từ chối hai lần.
- [ ] Độ chính xác khi chấm điểm với giọng thật, nhất là tiếng Nhật, Hàn, Trung.

### Việc cần tự thử

1. [ ] Bật "Tự động đọc" rồi chụp một đồ vật. Kết quả đúng: app đọc ngay tên theo ngôn ngữ học đầu tiên. Bấm loa của từng ngôn ngữ và loa tiếng Việt để nghe thử.
2. [ ] Thêm tiếng Nhật, Hàn hoặc Trung khi máy chưa tải giọng của ngôn ngữ đó. Bấm loa. Kết quả đúng: hiện hướng dẫn cài. Bấm "Mở cài đặt giọng đọc", tải giọng về, quay lại bấm loa. Kết quả đúng: nghe được.
3. [ ] Mở Luyện nói và từ chối quyền micro. Kết quả đúng: thấy hướng dẫn, app không crash. Cấp quyền trong Cài đặt rồi bấm "Thử lại".
4. [ ] Đọc đúng, đọc gần đúng và đọc sai một từ, xem app chấm thế nào. Thử cả tiếng Pháp, ví dụ chỉ nói "tasse" thay vì "la tasse".
5. [ ] Bật chế độ máy bay rồi luyện nói:
   - Máy có gói offline: vẫn chạy được.
   - Máy không có gói offline: app hiện hướng dẫn và nút "Thử qua mạng".

## Giai đoạn 4: Chủ đề và xuất CSV (CN 15, 17)

### Chỉ kiểm tra được trên máy thật

- [ ] Bảng chia sẻ của Android hiện ra và gửi được file CSV qua Drive, Gmail, Zalo, Files…
- [ ] Mở file CSV bằng Excel trên máy tính hoặc Google Sheets. Kết quả đúng: tiếng Việt, tiếng Nhật, tiếng Hàn và tiếng Trung đều hiện đúng, không lỗi font. File có BOM UTF-8 nên Excel phải tự nhận ra.
- [ ] Nếu Excel máy tính dùng dấu `;` làm dấu phân cách (cài đặt vùng Việt Nam), các cột có thể bị dồn vào một cột. Cần ghi lại xem có bị như vậy không.
- [ ] File tạm của app bị xóa sau khi chia sẻ. share_plus tự giữ một bản sao riêng của file trong bộ nhớ đệm, đến lần chia sẻ sau mới xóa. Đây là cách share_plus hoạt động, không phải lỗi của app.

### Việc cần tự thử

1. [ ] Ở Sổ từ, bấm từng chip chủ đề. Kết quả đúng: danh sách lọc đúng chủ đề và số trong ngoặc đúng với số từ. Kết hợp lọc chủ đề với "Đã thuộc" / "Chưa thuộc" và ô tìm kiếm.
2. [ ] Mở chi tiết một từ, bấm chip chủ đề và chọn chủ đề khác. Quay lại Sổ từ. Kết quả đúng: từ đó nằm ở chủ đề mới. Tắt app rồi mở lại. Kết quả đúng: chủ đề mới vẫn được giữ.
3. [ ] Bấm nút xuất CSV trên thanh tiêu đề Sổ từ. Kết quả đúng: tên file có dạng `lensvocab_so_tu_YYYYMMDD_HHmm.csv` và có đủ các từ trong sổ. Xuất luôn **toàn bộ sổ**, kể cả khi đang lọc.
4. [ ] Mở bảng chia sẻ rồi bấm ra ngoài để hủy. Kết quả đúng: hiện thông báo "Đã hủy chia sẻ" và app không lỗi.
5. [ ] Khi Sổ từ trống, kết quả đúng: nút xuất CSV bị khóa.
6. [ ] Lưu một từ có dấu phẩy hoặc dấu ngoặc kép trong câu ví dụ, xuất ra rồi mở bằng Excel. Kết quả đúng: các cột không bị lệch.

## Giai đoạn 5: Ôn tập và nhắc học (CN 18–22)

### Chỉ kiểm tra được trên máy thật

- [ ] **Hộp thoại xin quyền thông báo (Android 13+):**
  - Lúc mở app, hộp thoại **không** được hiện.
  - Hộp thoại chỉ hiện khi bấm "Giờ nhắc học" rồi chọn giờ.
- [ ] **Thông báo nhắc học có đến đúng giờ không:**
  - App hẹn kiểu "không chính xác tuyệt đối" (inexact), nên Android có thể dời vài phút, nhất là khi máy đang tiết kiệm pin.
  - Một số hãng (Xiaomi, Oppo, Vivo, Samsung…) có thể chặn thông báo nếu app bị "tối ưu pin". Ghi lại máy nào bị.
- [ ] **Biểu tượng nhỏ của thông báo:** app đang dùng icon của app, nên trên thanh trạng thái có thể hiện thành một hình tròn hoặc vuông trắng. Ghi lại để quyết định có làm icon thông báo riêng không.
- [ ] **Khởi động lại máy hoặc cập nhật app:** thông báo vẫn đến vào ngày hôm sau.
- [ ] **Nút "Mở Cài đặt" trong hộp thoại bị từ chối:** mở đúng trang thông báo của LensVocab chưa. Tùy hãng, có thể mở trang khác.
- [ ] **Nâng database từ bản cũ:** nếu máy còn bản app của Giai đoạn 2–4, cài đè bản mới. Từ đã lưu, lịch sử quét và cài đặt vẫn phải còn nguyên.
- [ ] **Desugaring:** tài liệu của flutter_local_notifications cảnh báo có máy Android 12L trở lên bị crash khi bật desugaring. Mở app trên máy Android 12L+ xem có bị không.
- [ ] **Săn đồ vật với ML Kit thật:** đồ vật app đưa ra có dễ được nhận đúng nhãn không. Ví dụ "Countertop", "Porcelain" có thể khó.

### Việc cần tự thử

1. [ ] Cá nhân → Giờ nhắc học → chọn giờ, ví dụ 2–3 phút sau giờ hiện tại → bấm "Không cho phép". Kết quả đúng:
   - Hiện hướng dẫn kèm nút "Mở Cài đặt".
   - Nhắc học vẫn "Đang tắt".
   - App không crash.
2. [ ] Bấm "Mở Cài đặt", bật thông báo cho app, quay lại và chọn giờ lần nữa. Kết quả đúng: hiện "Sẽ nhắc học lúc … mỗi ngày", và thông báo đến trong khoảng giờ đó. Bấm vào thông báo thì app mở ra.
3. [ ] Bấm nút tắt nhắc học. Kết quả đúng: hôm sau không còn thông báo.
4. [ ] Bật nhắc học rồi "Xóa toàn bộ dữ liệu". Kết quả đúng: không còn thông báo.
5. [ ] Tab Ôn tập → Đố vui:
   - Ảnh hiện trong câu hỏi là ảnh mình đã chụp.
   - Cố tình trả lời sai một câu. Ở màn kết quả, bấm "Ôn lại từ sai". Kết quả đúng: chỉ hỏi lại đúng từ đó.
6. [ ] Tab Ôn tập: số "từ cần ôn hôm nay" và số từ trong các hộp 1–5 thay đổi sau khi ôn. Hôm sau mở lại, các từ đã trả lời đúng hôm qua phải đến hạn ôn lại.
7. [ ] Thẻ lật:
   - Chạm thẻ thì thẻ lật ra tên các ngôn ngữ, có nút loa.
   - Bấm "Chưa nhớ". Kết quả đúng: thẻ đó gặp lại ở cuối lượt.
   - Ôn hết thì app báo đã ôn xong và có nút "Ôn thêm cả sổ từ".
8. [ ] Săn đồ vật:
   - Bấm "Bắt đầu săn" rồi "Đi săn". Kết quả đúng: sang tab Quét, có thanh cam "Săn đồ vật 0/5 · Còn: …".
   - Chụp đúng một đồ vật trong danh sách. Kết quả đúng: hiện "Săn được: … +10 điểm".
   - Chọn ảnh từ thư viện. Kết quả đúng: **không** được tính điểm.
9. [ ] Chuỗi ngày học: một ngày chỉ ôn tập, không quét gì. Kết quả đúng: chuỗi ngày vẫn tăng.
