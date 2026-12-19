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

## Giai đoạn 6: Quét liên tục, đọc chữ và thống kê (CN 6, 7, 23)

### Chỉ kiểm tra được trên máy thật

- [ ] **Quét liên tục:**
  - Nhãn có hiện đúng khi rê camera không, và có bị chậm hay giật không.
  - App xử lý tối đa khoảng 1 khung hình mỗi 0,7 giây. Cần thử xem máy có nóng hoặc tốn pin không.
  - Cách đổi khung hình camera sang dạng ML Kit đọc được (định dạng NV21 và hướng xoay) **chưa chạy thật lần nào**. Nếu nhãn hiện lung tung trong khi chụp thì đúng, ghi lại để mình sửa.
  - Bật quét liên tục rồi bấm chụp: ảnh phải chụp được bình thường. App tạm dừng luồng khung hình trước khi chụp.
  - Thử cả camera trước và camera sau.
- [ ] **Đọc chữ (ML Kit Text Recognition):** độ chính xác với nhãn và bao bì thật. App chỉ đọc chữ cái Latin; chữ Nhật, Hàn, Trung sẽ không đọc được.
- [ ] **Gói dịch (ML Kit Translation):**
  - Dung lượng thật của mỗi gói. App đang ghi "khoảng 30 MB" theo tài liệu của Google, chưa đo.
  - Gói Tiếng Anh có sẵn trên máy hay phải tải. App luôn kiểm tra cả gói Tiếng Anh vì ML Kit dịch qua tiếng Anh.
  - Chọn "Chỉ tải khi có Wi-Fi" trong lúc chỉ có 4G: app hiện "Đang tải…" và chờ. Cần xem có chờ mãi không.
  - **Quan trọng:** app không được tự tải gói khi bấm "Dịch". Kiểm tra bằng cách xem trong màn Dữ liệu ngoại tuyến, sau khi dịch, có gói nào tự xuất hiện không.
- [ ] **Icon thông báo mới (ic_stat_lensvocab):** trên thanh trạng thái phải hiện đúng hình khung quét có chữ A, không còn là ô trắng.
- [ ] **Quyền trong file manifest gộp:** từ Giai đoạn 2 đã có sẵn `WAKE_LOCK` và `com.google.android.c2dm.permission.RECEIVE`, do `firebase-iid` đi kèm ML Kit Image Labeling. Cần quyết định giữ hay bỏ, xem báo cáo Giai đoạn 6.

### Việc cần tự thử

1. [ ] **Quét liên tục:**
   - Ở tab Quét, bấm nút quét liên tục (hình tròn, cạnh nút flash) rồi rê camera qua cốc, ghế, điện thoại. Kết quả đúng: tên và % hiện ngay dưới khung.
   - Bấm vào tên. Kết quả đúng: mở màn kết quả như khi chụp.
   - Tắt app rồi mở lại. Kết quả đúng: công tắc vẫn giữ như trước.
2. [ ] **Chuyển tab khi đang quét liên tục:** đèn báo camera tắt; quay lại tab Quét thì quét tiếp.
3. [ ] **Đọc chữ:**
   - Chọn "Đọc chữ" rồi chụp một bao bì tiếng Anh. Kết quả đúng: thấy chữ đọc được và các từ có trong từ điển, ví dụ "apple → Quả táo".
   - Bấm lưu một từ vào sổ.
4. [ ] **Dịch khi chưa tải gói:** khi chưa tải gói, app báo "Cần tải gói dịch…" và **không** tự tải. Bật chế độ máy bay: các từ có trong từ điển vẫn hiện.
5. [ ] **Tải gói dịch:**
   - Bấm "Quản lý gói dịch", tải gói Tiếng Việt (và Tiếng Anh nếu cần), rồi quay lại bấm "Dịch". Kết quả đúng: có bản dịch.
   - Bật chế độ máy bay rồi dịch lại. Kết quả đúng: vẫn dịch được.
6. [ ] **Màn Dữ liệu ngoại tuyến** (Cá nhân → Dữ liệu ngoại tuyến):
   - Xóa một gói. Kết quả đúng: trạng thái về "Chưa tải".
   - Dòng "Giọng đọc" vẫn mở được cài đặt giọng đọc như trước.
7. [ ] **Thống kê** (Cá nhân → Thống kê):
   - Biểu đồ 7 ngày đúng với những gì đã học. Chạm vào một cột để xem số của ngày đó.
   - Tỉ lệ đúng và số liệu theo ngôn ngữ đúng sau khi làm vài lượt đố vui hoặc thẻ lật.
   - Bật chế độ tối: biểu đồ vẫn dễ đọc.

## Giai đoạn 7a: Từ của ngày, yêu thích, ghi chú, huy hiệu, mục tiêu, quyền riêng tư (CN 25–29, 34)

### Chỉ kiểm tra được trên máy thật

- [ ] **Nâng database lên bản 3:** cài đè bản mới lên bản Giai đoạn 6 đang có dữ liệu (không gỡ app). Sổ từ, lịch sử, kết quả ôn tập phải còn nguyên. Đã có test tự động cho bước nâng cấp, nhưng chưa thử trên máy.
- [ ] **Thông báo kèm từ của ngày:**
  - App hẹn sẵn 14 thông báo, mỗi ngày một từ, rồi thêm 1 thông báo lặp mỗi ngày với nội dung chung. Mỗi lần mở app thì hẹn lại từ đầu.
  - Cần xem thông báo có hiện đúng từ của ngày đó không (giống thẻ "Từ của ngày" ở tab Ôn tập).
  - Cần xem có bị hiện 2 thông báo cùng lúc không.
  - Cách hẹn này **chưa chạy thật lần nào**.
- [ ] **Dải thông báo huy hiệu / mục tiêu:** dải hiện ở đầu màn hình khoảng 4 giây. Cần xem nó có bị tai thỏ / camera đục lỗ che không, và có che thanh tiêu đề quá lâu không.
- [ ] **Trang Quyền riêng tư:**
  - Danh sách quyền trong trang lấy từ file manifest gộp của bản debug. Bản release có thể khác, ví dụ không có quyền `INTERNET` do Flutter thêm cho bản debug; nhưng ML Kit dịch cũng thêm `INTERNET` nên vẫn còn. Chưa build release để so.
  - Câu "ML Kit và Google Play services có thể tự gửi thông tin chẩn đoán về Google" là **chưa kiểm tra**: lấy theo tài liệu của Google, chưa đo mạng thật.
  - Sao lưu tự động của Android: đã tắt ở Giai đoạn 7b (xem bên dưới).

### Việc cần tự thử

1. [ ] **Từ của ngày** (tab Ôn tập, thẻ trên cùng):
   - Thấy ảnh hoặc emoji, tên Việt, tên theo ngôn ngữ học đầu tiên. Từ này chưa có trong sổ.
   - Bấm loa: nghe đúng giọng.
   - Bấm "Lưu vào sổ". Kết quả đúng: nút đổi thành "Đã có trong sổ từ", từ có trong tab Sổ từ, và thẻ vẫn giữ từ đó tới hết ngày.
   - Hôm sau mở app: thấy từ khác.
2. [ ] **Yêu thích:**
   - Bấm ngôi sao trên thẻ từ ở Sổ từ, và trong Chi tiết từ (góc trên bên phải).
   - Bấm lọc "Yêu thích": chỉ còn từ có sao. Thử kết hợp với "Chưa thuộc" và với chủ đề.
   - Tắt app rồi mở lại: sao vẫn còn.
3. [ ] **Ghi chú:**
   - Trong Chi tiết từ bấm "Ghi chú của bạn", gõ có dấu tiếng Việt, bấm Lưu.
   - Ở Sổ từ, gõ một chữ trong ghi chú vào ô tìm: từ đó hiện ra.
   - Xóa hết chữ rồi Lưu: ghi chú bị xóa.
4. [ ] **Huy hiệu** (Cá nhân → Huy hiệu):
   - Thấy 10 huy hiệu, cái chưa đạt có thanh tiến độ "x / y".
   - Lưu từ đầu tiên (nếu sổ trống), hoặc làm một lượt đố vui đúng hết 5 câu. Kết quả đúng: dải "Huy hiệu mới: …" hiện ở đầu màn hình, chỉ hiện 1 lần.
   - Người đang có sẵn dữ liệu cũ: lần đầu mở bản mới **không** bị hiện dồn nhiều huy hiệu.
5. [ ] **Mục tiêu hằng ngày:**
   - Tab Ôn tập: vòng "0/10". Bấm vào để chọn 5, 10 hoặc 20. Ở Cá nhân → "Mục tiêu mỗi ngày" cũng đổi được.
   - Ôn đủ số lượt (đố vui, thẻ lật, luyện nói, săn đồ vật đều tính). Kết quả đúng: dòng chúc mừng và dải "Đạt mục tiêu hôm nay" hiện 1 lần.
6. [ ] **Quyền riêng tư** (Cá nhân → Quyền riêng tư): mở được trang (không còn "sắp có"), đọc lại xem có dễ hiểu không.
7. [ ] **Xóa toàn bộ dữ liệu:** mục tiêu về 10, huy hiệu về 0, sao và ghi chú mất hết.

## Giai đoạn 7b: Đố nghe, ghép cặp, so sánh ngôn ngữ, sao lưu / khôi phục (CN 30–33)

### Chỉ kiểm tra được trên máy thật

- [ ] **Trình chọn file khi khôi phục:**
  - Dùng trình chọn file của Android qua đoạn code tự viết trong MainActivity.kt, không thêm thư viện. Đoạn này **chưa chạy thật lần nào**.
  - Cần thử chọn file từ Tải xuống, từ Google Drive và từ thẻ nhớ.
  - Cần thử bấm Hủy trong trình chọn file.
  - File được chép vào bộ nhớ đệm của app trước khi đọc. File lớn (nhiều ảnh) có thể mất vài giây.
- [ ] **Kích thước file sao lưu:** ảnh được giữ nguyên, không nén lại, nên sổ có nhiều ảnh thì file lớn. Cần xem gửi qua Zalo/Gmail có bị giới hạn dung lượng không.
- [ ] **"Đọc lần lượt":**
  - App chờ đọc xong từng ngôn ngữ (flutter_tts `awaitSpeakCompletion`) rồi nghỉ 0,4 giây.
  - Cần nghe thử xem có bị chồng tiếng hoặc ngắt giữa chừng không.
  - Bấm "Dừng" phải tắt tiếng ngay.
  - Ngôn ngữ chưa có giọng đọc thì bị bỏ qua và báo tên ở cuối.
- [ ] **Tắt sao lưu của Android (`allowBackup="false"` + `dataExtractionRules`):**
  - Kiểm tra bằng cách: Cài đặt → Google → Sao lưu, xem LensVocab có trong danh sách không.
  - Hoặc khi chuyển dữ liệu sang máy mới bằng cáp hay Smart Switch, xem dữ liệu app có bị chép theo không.
- [ ] **Câu nghe trong Đố vui** (Đố nghe đã gộp vào Đố vui ở Giai đoạn 8a): giọng đọc ja/ko/zh nếu máy chưa tải thì có thanh thông báo "Cách cài" (như ở các màn khác).

### Việc cần tự thử

1. [ ] **Đố nghe:** đã gộp vào Đố vui ở Giai đoạn 8a. Thử theo mục Giai đoạn 8a bên dưới.
2. [ ] **Ghép cặp** (Ôn tập → Ghép cặp):
   - Đồng hồ chạy từ lần chạm ảnh đầu tiên.
   - Chạm ảnh rồi chạm tên: đúng thì cặp mờ đi, sai thì tên viền đỏ và "Sai" tăng 1.
   - Xong 5 cặp: hiện thời gian. Lần đầu (hoặc nhanh hơn kỷ lục) có dòng "Kỷ lục mới!".
   - Học nhiều ngôn ngữ thì đổi ngôn ngữ bằng các nút phía trên.
3. [ ] **So sánh ngôn ngữ:** chế độ "Song song" đã bỏ ở Giai đoạn 8a. Thử "Đọc lần lượt" theo mục Giai đoạn 8a bên dưới.
4. [ ] **Sao lưu** (Cá nhân → Sao lưu / khôi phục → Tạo file sao lưu): chọn lưu vào Drive hoặc gửi cho chính mình.
5. [ ] **Khôi phục trên máy khác** (hoặc sau khi "Xóa toàn bộ dữ liệu"):
   - Chọn file .lvbak. App hiện số từ / ảnh / lượt ôn và hỏi lại; bấm "Hủy" thì không đổi gì.
   - Bấm "Khôi phục": sổ từ, ảnh, ghi chú, sao, lịch sử, mục tiêu, giờ nhắc học quay lại như máy cũ.
6. [ ] **File hỏng:** chọn một file bất kỳ (ví dụ ảnh .jpg) để khôi phục. Kết quả đúng: báo "không phải file sao lưu" và dữ liệu hiện có vẫn còn.

## Giai đoạn 8a: Dọn chức năng trùng lặp (gộp Đố nghe vào Đố vui, bỏ chế độ Song song)

### Chỉ kiểm tra được trên máy thật

- [ ] **Câu nghe trong Đố vui:**
  - App tự đọc tên khi sang câu nghe.
  - Nếu vừa trả lời câu trước mà còn đang đọc, cần nghe thử xem tiếng có bị chồng lên nhau không.
- [ ] **Dòng đang đọc được tô sáng:** khi "Đọc lần lượt", màu tô sáng phải dễ thấy ở cả chế độ sáng và chế độ tối.

### Việc cần tự thử

1. [ ] **Ôn tập:** không còn mục "Đố nghe" riêng. Dòng chữ của mục "Đố vui" nói có 3 dạng câu hỏi.
2. [ ] **Đố vui**, ở câu 1 có 3 nút dạng câu hỏi, mặc định chọn "Trộn cả hai":
   - Trộn: có câu nhìn ảnh chọn tên, có câu nghe chọn ảnh.
   - "Nghe chọn ảnh": câu nào cũng tự đọc, có nút "Nghe lại", chọn 1 trong 4 ảnh.
   - "Nhìn ảnh chọn tên": giống đố vui cũ.
   - "Ôn lại từ sai" giữ dạng câu hỏi đã chọn.
3. [ ] **Đúng hết 5/5 ở dạng Trộn:** được tính huy hiệu "đố vui đúng hết" và tính vào vòng mục tiêu hằng ngày.
4. [ ] **Thống kê:** có 2 dòng "Đố vui – nhìn ảnh chọn tên" và "Đố vui – nghe chọn ảnh". Số lượt "Đố nghe" làm từ trước vẫn còn, nằm ở dòng "nghe chọn ảnh".
5. [ ] **Chi tiết từ:**
   - Không còn nút "Danh sách | Song song". Nút "Đọc lần lượt" nằm ngay trên danh sách.
   - Bấm "Đọc lần lượt": dòng đang đọc sáng lên. Bấm "Dừng": hết tô sáng, im tiếng.

## Giai đoạn 8b: Nhận diện chắc hơn (CN 35, 36, 38, 39)

### Các ngưỡng tạm: giá trị tạm, cần chỉnh khi thử trên máy thật

Mọi ngưỡng nằm trong một file: `lib/services/recognition_tuning.dart` (lớp `Tuning`). Các số dưới đây **chưa được đo trên máy thật**. Tôi tự đặt cho hợp lý, nên phải chỉnh lại theo số liệu bạn thu được.

| Hằng số | Giá trị tạm | Dùng để |
|---|---|---|
| `minConfidence` | 0.45 (trước 17/12 là 0.55, thang điểm cũ) | Từ mức này trở lên là "đủ tin cậy": ảnh chụp có kết quả, khung hình quét liên tục được tính phiếu |
| `labelerThreshold` | 0.3 | ML Kit bỏ các nhãn dưới mức này (giá trị cũ, chỉ chuyển vào file này) |
| `preferDictionaryRatio` | 0.8 | Ưu tiên nhãn có trong từ điển nếu đạt 80% độ tin cậy của nhãn cao nhất (giá trị cũ) |
| `sharpPhoto` | 80 | Ảnh chụp / ảnh thư viện có độ nét dưới mức này là "mờ" |
| `sharpFrame` | 50 | Khung hình quét liên tục có độ nét dưới mức này là "mờ" |
| `sharpnessSampleSize` | 512 px | Thu ảnh về cạnh dài khoảng chừng này rồi mới đo độ nét. Đổi số này thì phải đo lại 2 ngưỡng độ nét |
| `liveFrameInterval` | 250 ms | Hai khung hình được nhận diện cách nhau ít nhất chừng này (trước 8b là 700 ms) |
| `liveWindow` | 900 ms | Chỉ gộp các khung hình trong khoảng thời gian gần nhất này |
| `liveMinVotes` | 2 | Số khung cùng một nhãn để nhãn đó hiện ra. Cũng là số khung "không thấy gì" để ẩn nhãn |
| `tapCropFraction` | 0.35 | Vùng cắt khi chạm ảnh: cạnh bằng 35% cạnh ngắn của ảnh |
| `tapCropMinPx` | 160 px | Cạnh vùng cắt nhỏ nhất (tính trên ảnh gốc) |
| `cropDecodeMaxPx` | 1600 px | Khi cắt, chỉ giải mã ảnh ở cạnh dài tối đa chừng này để đỡ tốn RAM |
| `minObjectArea` (8c) | 0.02 | Bỏ đồ vật có khung nhỏ hơn 2% diện tích ảnh |
| `objectCropPadding` (8c) | 0.1 | Nới khung đồ vật mỗi bên 10% trước khi cắt để gắn nhãn |
| `centerWeight` (8c) | 0.5 | Mức ưu tiên đồ vật gần giữa ảnh khi chọn đồ vật nổi bật nhất |
| `detectTimeout` (8c) | 3 giây | Chờ Object Detection tối đa chừng này, quá thì chạy như cũ |
| `boxShowDuration` / `boxFadeDuration` (8c) | 1 giây / 0,6 giây | Viền hiện rõ rồi mờ dần |

"Độ nét" là phương sai Laplacian trên ảnh xám (thang 0–255): càng nhiều cạnh sắc thì số càng lớn. Ảnh trắng trơn cho số 0.

### Cách thu số liệu để chỉnh ngưỡng

Hiện app **chưa hiện** số độ nét lên màn hình. Lúc thu số liệu, bạn nhắn tôi để thêm tạm một dòng log in ra **nhãn, độ tin cậy, độ nét và kết luận** của mỗi ảnh và mỗi khung hình. Bạn đọc log bằng `flutter run` hoặc `adb logcat`. Thu xong thì gỡ dòng log đó.

1. **Chuẩn bị** khoảng 5 đồ vật quen thuộc có trong từ điển (cốc, sách, ghế, điện thoại, chai nước…). Thử ở 2 kiểu ánh sáng: đủ sáng và hơi tối.
2. **Ảnh rõ:** chụp mỗi đồ vật 2–3 lần, giữ máy yên, đồ vật chiếm phần lớn khung hình.
3. **Ảnh mờ:**
   - Chụp lại các đồ vật đó trong lúc rung tay hoặc lia máy.
   - Chụp lại khi để máy quá gần, để camera không lấy nét được.
   - Thêm vài ảnh mờ từ thư viện.
4. **Ảnh nhiều đồ vật:**
   - Chụp 3–5 cảnh có 2–3 đồ vật cùng lúc (cốc cạnh sách trên bàn…).
   - Trên màn kết quả, chạm lần lượt vào từng đồ vật. Ghi lại chạm vào đâu thì ra nhãn gì.
5. **Quét liên tục:**
   - Rê camera chậm qua từng đồ vật, rồi rê nhanh.
   - Ghi lại nhãn có hiện ra không, hiện chậm bao lâu và có bị nhảy qua lại không.
6. **Ghi vào bảng**, mỗi ảnh một dòng:

   | Ảnh | Rõ / mờ (mắt bạn thấy) | Nhãn đúng | Nhãn app ra | Độ tin cậy | Độ nét | App báo gì |
   |---|---|---|---|---|---|---|

7. **Gửi bảng cho tôi**, tôi chỉnh ngưỡng theo nguyên tắc sau:
   - `sharpPhoto` đặt ở giữa: độ nét của ảnh bạn thấy rõ phải cao hơn, ảnh bạn thấy mờ phải thấp hơn.
   - `minConfidence` đặt thấp hơn hầu hết các nhãn đúng và cao hơn hầu hết các nhãn sai.
   - Quét liên tục: nhãn hiện chậm quá thì giảm `liveMinVotes` hoặc `liveFrameInterval`. Nhãn nhảy nhiều thì tăng `liveWindow` hoặc `liveMinVotes`.
   - Chạm ảnh: thường ra nhãn của cả cảnh (ví dụ "Table" thay vì "Cup") thì giảm `tapCropFraction`. Không nhận ra gì thì tăng nó.

### Chỉ kiểm tra được trên máy thật

- [ ] **Độ nét khung hình quét liên tục:** app đọc kênh sáng (Y) từ khung hình NV21 của camera. Chưa chắc mọi máy đều gửi đúng định dạng này.
- [ ] **Chạm ảnh chụp dọc:**
  - Ảnh camera thường ghi chiều xoay trong EXIF. App giải mã ảnh bằng chính bộ giải mã Flutter dùng để hiện ảnh, nên cắt sẽ đúng chiều.
  - Điều này **chưa kiểm chứng trên máy thật**. Phải thử chạm vào đồ vật ở góc ảnh chụp dọc xem cắt có đúng chỗ không.
- [ ] **Tốc độ:**
  - Ảnh lớn: đo độ nét mất bao lâu, chạm ảnh chờ bao lâu.
  - Quét liên tục lúc này nhận diện khoảng 4 khung/giây (trước đây khoảng 1,4 khung/giây). Xem máy có nóng hay giật không.
- [ ] **Từ điển mới:** bản dịch của 100 nhãn mới do AI dịch, **chưa kiểm chứng**. Soát kỹ các nhóm từ đã liệt kê trong báo cáo Giai đoạn 8b.

### Việc cần tự thử

1. [ ] **Ảnh rõ:** chụp một đồ vật rõ. Màn kết quả hiện như cũ, không có dòng cảnh báo.
2. [ ] **Hơi mờ mà vẫn nhận ra:** có kết quả, kèm dòng "Ảnh hơi mờ, kết quả có thể chưa chính xác".
3. [ ] **Mờ hẳn:** báo "Ảnh quá mờ, không nhận diện được. Hãy giữ máy yên rồi chụp lại", không vào màn kết quả, không ghi lịch sử.
4. [ ] **Rõ nhưng không có gì đáng tin** (bức tường trơn, trần nhà): báo "Không tìm được kết quả".
5. [ ] **Ảnh thư viện:** chọn một ảnh mờ và một ảnh rõ. Cách báo giống như khi chụp.
6. [ ] **Quét liên tục:**
   - Nhãn hiện sau khoảng nửa giây.
   - Rê qua lại giữa 2 đồ vật thì nhãn không nhảy liên tục.
   - Lia máy nhanh (khung mờ) thì nhãn cũ vẫn giữ, không bị xóa.
   - Chĩa vào chỗ trống khoảng 1 giây thì nhãn mất.
7. [ ] **Chạm ảnh trên màn kết quả:**
   - Không có dòng gợi ý nào trên ảnh (đã bỏ ở Giai đoạn 8c).
   - Chạm vào một đồ vật khác: có vòng tròn đánh dấu, rồi tên đổi sang đồ vật đó.
   - Mở Lịch sử: lượt quét ghi tên mới.
   - Chạm vào chỗ trống: báo "Không nhận ra đồ vật ở đây", tên giữ nguyên.
8. [ ] **Từ điển:** quét người, cảnh vật (bầu trời, bãi biển, núi…), hoạt động (chạy, nhảy múa…). Có tên tiếng Việt, xếp vào chủ đề "Con người", "Cảnh vật", "Hoạt động".

## Giai đoạn 8c: Nhiều đồ vật trong một ảnh (CN 37)

Thư viện mới: `google_mlkit_object_detection` 1.0.3 (bạn đã duyệt). Các ngưỡng của 8c nằm trong bảng ngưỡng ở mục 8b phía trên, cũng là **giá trị tạm, cần chỉnh khi thử trên máy thật**. Log bản debug có thêm dòng `[8c-vat]`: số khung tìm được, nhãn của từng vùng cắt và đồ vật nào được giữ.

### Chỉ kiểm tra được trên máy thật

- [ ] **Tải mô hình:** Google ghi mô hình tìm đồ vật có thể phải tải qua Google Play services. Chưa biết trên máy bạn nó tải lúc nào, mất bao lâu.
- [ ] **Khung đúng chỗ:**
  - Ảnh chụp dọc có ghi chiều xoay trong EXIF. Cần xem viền có khoanh đúng đồ vật không, hay bị lệch hoặc xoay.
  - Phần này **chưa kiểm chứng**.
- [ ] **Tốc độ:** mỗi ảnh có nhiều đồ vật phải gắn nhãn thêm tối đa 5 lần. Đo thời gian từ lúc bấm chụp tới khi hiện kết quả.
- [ ] **Không treo khi chưa có mô hình:**
  - App chờ Object Detection tối đa 3 giây rồi chạy như cũ.
  - Nếu chụp lúc chưa có mạng mà phải chờ lâu, ghi lại thời gian chờ.

### Việc cần tự thử

1. [ ] **Lần đầu, ở chế độ máy bay:**
   - Cài app mới (hoặc xóa dữ liệu Google Play services nếu muốn thử lại từ đầu), bật chế độ máy bay.
   - Chụp một bàn có 2–3 đồ vật. App phải chạy bình thường: có kết quả cả ảnh như trước, **không có viền**, không báo lỗi lạ, không treo.
   - Chạm vào ảnh vẫn nhận diện được vùng quanh chỗ chạm (CN 38).
2. [ ] **Bật mạng:** tắt chế độ máy bay, để máy có mạng vài phút cho thư viện tự tải mô hình. Chụp lại cảnh đó: lần này **phải có viền**.
   - Nếu vẫn không có viền: xem log `[8c-vat]`. Nếu dòng log báo "khong tim duoc khung" thì mô hình chưa tải xong, chờ thêm rồi thử lại.
3. [ ] **Viền:**
   - Viền xanh hiện quanh các đồ vật khoảng 1 giây rồi mờ dần.
   - Không có dòng gợi ý nào.
   - Không có viền khi đang ngắm camera.
4. [ ] **Đồ vật nổi bật nhất:** khung kết quả bên dưới là đồ vật to và gần giữa ảnh nhất.
5. [ ] **Bấm vào đồ vật khác sau khi viền đã ẩn:**
   - Viền của đồ vật đó sáng lại rồi mờ đi.
   - Tên, độ chính xác, phát âm đổi theo đồ vật đó.
   - Bấm "Lưu vào sổ" thì lưu đồ vật đó. Lịch sử ghi tên đồ vật đó.
6. [ ] **Bấm chỗ không có đồ vật:** cắt vùng quanh chỗ bấm để nhận diện (CN 38). Không ra thì báo "Không nhận ra đồ vật ở đây".
7. [ ] **Ảnh chỉ có 1 đồ vật:** chạy như trước (gắn nhãn cả ảnh, không viền).
8. [ ] **Mở lại từ Lịch sử:** không có viền, vì vị trí các đồ vật không được lưu. Chạm ảnh vẫn nhận diện được vùng quanh chỗ chạm.
9. [ ] **Quyền riêng tư:** có mục "Mô hình tìm đồ vật" trong phần "Khi nào app cần mạng".

## Kiểm thử trên máy thật, 16–17/12/2026 (bản release)

Máy: Samsung SM-A346E, Android, chế độ tối, máy đang tắt "phản hồi rung khi chạm".
Bản cài: release, versionCode 2001, cài đè lúc 2026-12-16 23:19:49. firstInstallTime vẫn là 2026-12-14 23:40:42, dữ liệu không mất.
Thời gian thử: 16/12 23:25 → 17/12 00:06. Văn cầm máy thao tác. Claude chỉ đọc log và chụp màn hình qua adb, không chạm vào máy.
Bản release không in log `[8b-anh]`, `[8c-vat]` (chỉ có ở bản debug), nên không có số liệu nhận diện chi tiết.

Ký hiệu: ✅ đạt · ⚠️ chạy được nhưng chưa ổn · ❌ lỗi · ⬜ chưa thử. "Văn xác nhận" là mục Claude không tự xem được qua ảnh màn hình.

### Tóm tắt lỗi và chỗ chưa ổn (chưa sửa, chờ Văn quyết)

1. ❌ **Gõ từ: bàn phím che nút "Kiểm tra".** Phải đóng bàn phím mới bấm được (Văn xác nhận).
2. ⚠️ **Mạng có sóng nhưng không vào được internet:** app vẫn gọi Gemini, chờ đủ 12 giây (`TimeoutException`) rồi mới chuyển sang nhận diện offline. Gặp 4 lần trong buổi thử. Khi bật chế độ máy bay thì app bỏ qua Gemini ngay (4–10 ms), chạy đúng.
3. ⚠️ **Nhận diện offline sai nhiều mà độ chính xác vẫn cao.** Tối 16/12 chụp offline 7 lần, đúng 2 (chuột 66%, giày 82%). Sai 5:
   - hũ thủy tinh → "Bánh xe" 70%
   - chùm chìa khóa → "Bánh xe" 72%
   - khối Rubik → "Bức tường" 86% và 87% (chụp 2 lần)
   - ly giữ nhiệt → "Bát đĩa" 80%

   Kết quả sai vẫn mở ô trong Album. Ví dụ ô "Điện thoại di động" đang dùng ảnh chụp laptop.

   Màn kết quả không cho biết đang dùng Gemini hay offline.
4. ⚠️ **Nhánh Gemini chưa chạy thành công lần nào trong buổi thử.** Lần 1 (23:26, có wifi) Gemini báo "overloaded". Các lần sau đều hết giờ sau 12 giây. Chưa rõ do wifi lúc đó không vào được internet hay do Gemini chậm.
5. ⚠️ **Đọc chữ không chọn được tiếng Việt làm ngôn ngữ nguồn.** Ô "Chữ trên ảnh là" mặc định Tiếng Anh. Chụp chữ Việt thì phần dịch ra chuỗi vô nghĩa (dính chữ, sai dấu, có cả emoji ❤️) mà không có cảnh báo nào.
6. ⚠️ **Đúng hay Sai: bấm bừa vẫn được kỷ lục.** Văn bấm bừa 121 câu (đúng 59, sai 62), được 59 điểm và "Kỷ lục mới!". Câu sai không bị trừ điểm. 121 câu này cũng làm biểu đồ Thống kê ngày 16/12 vọt lên 111 lượt.
7. ⚠️ **Rung:** app có gọi rung (log hệ thống ghi 5 lần ở Đố vui, 2 lần ở Gõ từ). Nhưng máy đang tắt "phản hồi rung khi chạm" nên Android bỏ qua (`IGNORED_FOR_SETTINGS`). Người dùng tắt cài đặt này sẽ không thấy rung. Chưa thử khi bật cài đặt.
8. ⚠️ **Thống kê ghi "Ghép cặp 0 lần"** dù Văn xác nhận đã nối đủ 5 cặp ở mục 10. Đọc code thấy `match_screen.dart` có gọi `recordReview(... mode: ReviewMode.match)` và `countsByMode` đếm mọi lượt. Chưa tìm ra nguyên nhân. Cần chơi lại 1 lượt Ghép cặp rồi xem Thống kê.
9. Điểm nhỏ:
   - "Mục tiêu hôm nay" hiện số vượt mục tiêu: 19/10, rồi 15/10; vòng ở tab Ôn tập là 151/10.
   - Gõ từ: trả lời đúng rồi mà dòng gợi ý vẫn là `keyboar_`, chưa điền chữ cuối.
   - Bấm giữ ở trang Nguồn ảnh hiện hai thông báo chồng nhau: "Đã chép đường dẫn ảnh gốc" của app và "Đã sao chép." của Android.
   - Nhãn "Tỉ lệ trả lời đúng" vẫn ghi "(đố vui, thẻ lật, luyện nói)", chưa nhắc các kiểu mới.
   - Màn kết quả Đúng hay Sai để trống nửa trên.
   - Album: tên dài bị cắt ("Màn hình máy tí…").
   - Album, chủ đề Nội thất: hai ô dùng ảnh trông giống hệt nhau.

### Kết quả từng mục

1. ✅ **Mở app:**
   - Log `[khoi-dong] nap xong 151ms`. Hai lần mở lại sau đó: 321 ms và 286 ms. `[gemini] lam nong xong` 1,6–2,7 giây.
   - Không có crash.
   - ⬜ Hiệu ứng màn chờ (logo, lời chào 7 thứ tiếng): Văn chưa xác nhận, Claude không chụp kịp.
2. **Trang chủ:**
   - ✅ Thẻ "Thử thách hôm nay" có 3 nhiệm vụ, mỗi nhiệm vụ có thanh tiến độ.
   - ✅ "Từ của ngày" có ảnh thật: Nhạc công, rồi Thác nước sau 0 giờ.
   - ⚠️ Nút tắt Album nằm ở hàng nút nhanh bên dưới, không nằm trong thẻ thử thách. Cần Văn xem lại thiết kế muốn đặt ở đâu.
   - ✅ Qua 0 giờ ngày 17/12, mục tiêu về 0/10 và thử thách về 0/3 với nhiệm vụ mới (Luyện nói 3 từ). Sau khi ôn, chuỗi ngày tăng từ 3 lên 4.
3. **Chụp đồ vật:**
   - ✅ Màn kết quả đủ 7 thứ tiếng, có phiên âm, nút nghe, nút mic, Chụp lại, Lưu vào sổ.
   - ✅ Nút X quay về đúng màn trước (Văn xác nhận).
   - ✅ Chế độ máy bay: chuyển sang offline ngay.
   - ⚠️ Có sóng mà không có internet: chờ 12 giây (lỗi 2).
   - ⚠️ Nhận diện offline sai nhiều (lỗi 3).
   - ⬜ Gemini trả kết quả thành công: chưa thử được (lỗi 4).
4. **Đọc chữ:**
   - ✅ Là màn camera riêng (Văn xác nhận).
   - ✅ Chỉ đọc chữ trong khung: log `[doc-chu] trong khung: 447 ky tu` / `274 ky tu`, dòng cuối bị cắt đúng mép khung.
   - ✅ Chữ tiếng Anh dịch sang tiếng Việt đọc hiểu được. Có vài chỗ sai do bộ dịch trên máy: "MET" dịch thành "đã gặp", OCR đọc "immigratior" nên dịch thành "bất động sản". App có ghi chú "Bản dịch máy… có thể chưa chính xác".
   - ⚠️ Chữ Việt thì không dịch được (lỗi 5).
   - Phần "Từ có trong từ điển" báo không có từ nào cho đoạn tiếng Anh có "test", "world". Chưa kiểm tra từ điển offline gồm những từ nào.
5. ✅ **Đố vui:**
   - Có ảnh thật.
   - Mỗi lượt chỉ một ngôn ngữ.
   - Có pháo giấy khi đúng hết (Văn xác nhận).
   - ⚠️ Rung (lỗi 7).
6. **Gõ từ:**
   - ✅ Có ảnh thật và gợi ý chữ cái.
   - ✅ Gõ đúng hiện "Chính xác!". Gõ sai phản hồi rõ (Văn xác nhận).
   - ❌ Bàn phím che nút "Kiểm tra" (lỗi 1).
   - Văn chỉ làm tới câu 2/8, chưa xem màn kết quả cuối.
7. ✅ **Xếp chữ cái:**
   - Chạm chữ để xếp: "Mái nhà" xếp thành `r o o f`.
   - Xóa chữ cuối chạy đúng. Từ có dấu cách xử lý ổn (Văn xác nhận).
8. **Đúng hay Sai:**
   - ✅ Có chọn ngôn ngữ, đếm ngược 60 giây.
   - ✅ Có điểm, đúng/sai, chuỗi đúng dài nhất, "Kỷ lục mới!", pháo giấy khi phá kỷ lục.
   - ⚠️ Bấm bừa vẫn được kỷ lục (lỗi 6).
9. ✅ **Bài tập câu** (điền từ, nghe, ghép câu có ảnh gợi ý): Văn xác nhận đã thử trước đó và ổn. Claude không xem được qua ảnh màn hình.
10. ✅ **Ghép cặp, Thẻ lật, Săn đồ vật:** Văn xác nhận cả ba chạy ổn. Log không có lỗi. Lưu ý lỗi 8 về Thống kê.
11. ✅ **Album:**
    - "Đã sưu tập 27/275 đồ vật" có thanh tiến độ, kèm "Đủ một chủ đề: 0/13".
    - Mỗi chủ đề có thanh tiến độ và số đếm.
    - Ô chưa có màu xám, có ổ khóa và tên "???".
    - Nút "Chụp" ở ô khóa mở camera (đã chụp giày từ đây).
    - Bấm chủ đề mở đủ 20 ô ("Đồ điện tử · 7/20"). Bấm ô đã có mở chi tiết từ (Văn xác nhận).
    - Giày vừa lưu xuất hiện ngay trong Album.
12. **Pháo giấy kèm lời chúc:**
    - ✅ Khi đạt mục tiêu ôn ngày 17/12, pháo giấy và lời chúc hiện 1 lần, lượt sau không hiện lại (Văn xác nhận). Trang chủ ghi 15/10 lượt.
    - ⬜ Khi hoàn thành thử thách: chưa thử. Thử thách 17/12 vẫn 0/3.
13. **Cá nhân:**
    - ✅ Trang "Nguồn ảnh" có lời giới thiệu (Wikimedia Commons, các loại giấy phép). Mỗi dòng có ảnh nhỏ, tên Việt/Anh, tác giả, giấy phép.
    - ✅ Bấm giữ thì chép link: hiện "Đã chép đường dẫn ảnh gốc".
    - ⬜ Chưa kiểm tra danh sách có đủ 275 dòng, chưa dán thử link đã chép.
    - ✅ Thống kê có thêm Gõ từ (3 lần), Xếp chữ cái (2 lần), Đúng hay Sai (121 lần).
    - ⚠️ Ghép cặp 0 lần (lỗi 8).
14. **Chế độ tối:**
    - ✅ Cả buổi thử ở chế độ tối. Các màn mới (Đúng hay Sai, Gõ từ, Xếp chữ cái, Album, Nguồn ảnh, Thống kê) dễ đọc, không lỗi màu.
    - ⬜ Chế độ sáng: chưa thử.

### Chưa thử

- [ ] Hiệu ứng màn chờ (mục 1).
- [ ] Gemini trả kết quả thành công khi có internet thật (mục 3).
- [ ] Pháo giấy khi hoàn thành cả 3 nhiệm vụ thử thách (mục 12).
- [ ] Nguồn ảnh đủ 275 dòng; link chép ra đúng (mục 13).
- [ ] Rung khi bật "phản hồi rung khi chạm" trong cài đặt máy.
- [ ] Chơi lại 1 lượt Ghép cặp rồi xem Thống kê (lỗi 8).
- [ ] Chế độ sáng.

### Danh sách cần sửa (gộp từ buổi thử 16–17/12, để sửa một lần)

Claude đã đọc code để tìm đúng chỗ, **chưa sửa gì**. Cách sửa ghi bên dưới chỉ là gợi ý, Văn chọn trước khi làm. Các mục xếp theo mức độ, mỗi mục ghi file cần đụng tới. Mục nào cần Văn quyết thì có ghi chú **[Văn chọn]**.

#### A. Lỗi, nên sửa

1. [x] **Gõ từ: bàn phím che nút "Kiểm tra".** _(đã sửa 17/12, chưa thử lại trên máy)_
   - Chỗ: `lib/screens/spell_screen.dart`, `_typingBody` (dòng ~200–258). Màn là một `ListView`. Hàng nút "Gợi ý thêm" / "Kiểm tra" nằm dưới ô nhập nên bị bàn phím che.
   - Đã có sẵn: bấm Enter/Xong trên bàn phím là nộp bài (`onSubmitted: (_) => submit()`). Nhưng người dùng không biết.
   - Gợi ý: đặt hàng nút ngay trên ô nhập, hoặc cho `scrollPadding` của `TextField` đủ lớn để nút hiện ra khi bàn phím mở.
   - Thử lại trên máy: mở Gõ từ, bàn phím bật lên, phải thấy nút "Kiểm tra".
2. [x] **Có sóng nhưng không vào được internet thì phải chờ 12 giây.** _(đã sửa 17/12 theo (b) + giới hạn lượt 1, chưa thử lại trên máy)_
   - Chỗ: `lib/services/cloud_vision.dart`, hàm `online()` (dòng ~457). Hàm này chỉ tra DNS tên máy chủ Gemini (`InternetAddress.lookup`, tối đa 2 giây). Khi máy có sóng 5G nhưng hết data, DNS vẫn trả lời được, nên app tưởng có mạng và chờ Gemini hết `timeout = 12 giây` (dòng 343).
   - Gợi ý **[Văn chọn]**:
     - (a) Giảm timeout, ví dụ 6–8 giây.
     - (b) Thay tra DNS bằng một yêu cầu HTTPS nhỏ, có timeout ~2 giây.
     - (c) Trong lúc chờ, hiện chữ "Đang hỏi Gemini… / Chuyển sang nhận diện trên máy" để người dùng biết.
3. [ ] **Thống kê ghi "Ghép cặp 0 lần" dù đã chơi xong một lượt.** _(17/12: chưa tái hiện được, xem mục "Đã sửa")_
   - Code thì có ghi: `lib/screens/match_screen.dart` dòng ~116 gọi `recordReview(... mode: ReviewMode.match)`. `lib/data/stats.dart` `countsByMode` đếm mọi lượt. `lib/data/sqlite_repository.dart` lưu và đọc `mode` theo tên.
   - **Chưa tìm ra nguyên nhân.** Trước khi sửa, cần chơi lại 1 lượt Ghép cặp rồi xem Thống kê. Nếu vẫn 0 thì đọc dữ liệu bảng `reviews` trong máy (bản debug) để xem có dòng `mode = match` không.

#### B. Chưa ổn, nên sửa

4. [x] **Đúng hay Sai: bấm bừa vẫn được kỷ lục.** _(đã sửa 17/12 theo (a) + (b) + (c), chưa thử lại trên máy)_
   - Chỗ: `lib/screens/speed_screen.dart` dòng ~111–130. `_score++` khi đúng, `_wrong++` khi sai, và kỷ lục lấy `_score`.
   - Gợi ý **[Văn chọn]**:
     - (a) Điểm = đúng − sai, không âm.
     - (b) Sai thì khóa nút khoảng 0,5–1 giây.
     - (c) Giữ cách tính điểm, nhưng câu sai không được tính vào mục tiêu ngày.
   - Lưu ý: 121 câu bấm bừa đã được tính vào mục tiêu ngày và biểu đồ Thống kê.
5. [x] **Nhận diện offline sai mà độ chính xác vẫn cao (70–87%).** _(đã sửa 17/12 theo (b) + (c); chưa chỉnh ngưỡng)_ Ra "Bánh xe" 2 lần, "Bức tường" 2 lần.
   - Chỗ: ngưỡng ở `lib/services/recognition_tuning.dart` (bảng ngưỡng tạm ở mục 8b phía trên).
   - Gợi ý **[Văn chọn]**:
     - (a) Kết quả offline có độ tin cậy thấp thì hiện kiểu "Có thể là…" kèm 2–3 lựa chọn.
     - (b) Ghi nhỏ "Nhận diện trên máy" trên màn kết quả để người dùng biết không phải Gemini.
     - (c) Chỉ mở ô Album khi người dùng bấm "Lưu vào sổ", không mở khi chỉ chụp. Hiện tại `collectedIds()` trong `lib/state/app_state.dart` mở ô cho mọi lượt chụp nhận ra được, kể cả nhận sai.
   - Muốn chỉnh ngưỡng thì cần bản debug để có log `[8b-anh]`. Đây là việc riêng, không gộp vào lần sửa này.
6. [x] **Đọc chữ: chụp chữ Việt thì dịch ra chữ rác, không có cảnh báo.** _(đã sửa 17/12 theo (a) + tự nhận chữ Việt, chưa thử lại trên máy)_
   - Chỗ: `lib/services/translation.dart` dòng 15 `ocrSourceLangs = ['en', 'fr', 'de', 'es']`. `lib/screens/text_result_screen.dart` dòng 28 mặc định `_from = 'en'`.
   - Gợi ý **[Văn chọn]**:
     - (a) Thêm `'vi'` vào danh sách nguồn. ML Kit nhận được chữ Latin có dấu, và có gói dịch vi.
     - (b) Thấy nhiều ký tự có dấu tiếng Việt thì hiện "Chữ này có vẻ là tiếng Việt" và ẩn phần dịch.
7. [x] **Rung chỉ chạy khi máy bật "phản hồi rung khi chạm".** _(17/12: Văn chọn (a), giữ như hiện tại, không thêm thư viện)_
   - Chỗ: `lib/widgets/celebrate.dart` dòng 9–15. `hapticAnswer` dùng `HapticFeedback.lightImpact/heavyImpact`. Android bỏ qua lệnh này khi người dùng tắt phản hồi chạm (log `IGNORED_FOR_SETTINGS`).
   - Gợi ý **[Văn chọn]**:
     - (a) Giữ nguyên, vì tôn trọng cài đặt của người dùng, và ghi điều này vào báo cáo.
     - (b) Dùng gói rung riêng. Gói này là **thư viện mới, cần Văn duyệt**.

#### C. Điểm nhỏ, sửa cùng lúc cho gọn

8. [x] **Mục tiêu hiện số vượt** _(đã sửa 17/12)_ ("19/10 lượt", "15/10", vòng "151/10").
   - Chỗ: `lib/screens/home_screen.dart` dòng 73, và vòng mục tiêu ở tab Ôn tập (`lib/screens/review_screen.dart`).
   - Gợi ý: khi đạt thì hiện "10/10 ✓" hoặc "Đã đạt (15 lượt)".
9. [x] **Gõ từ: trả lời đúng rồi mà gợi ý vẫn là `keyboar_`.** _(đã sửa 17/12)_
   - Chỗ: `lib/screens/spell_screen.dart` dòng ~203 `spellHint(answer, _hints)`.
   - Gợi ý: khi `done` thì hiện đủ chữ, ví dụ `spellHint(answer, letterCount(answer))`.
10. [x] **Nhãn "Tỉ lệ trả lời đúng" ghi "(đố vui, thẻ lật, luyện nói)".** _(đã sửa 17/12)_
    - Thực tế `accuracyOf` tính mọi kiểu trừ Săn đồ vật (`_graded` ở `lib/data/stats.dart` dòng 55).
    - Chỗ sửa nhãn: `lib/screens/stats_screen.dart` dòng 116, và chú thích ở `lib/data/stats.dart` dòng 57, `lib/data/repository.dart` dòng 90.
    - Gợi ý: đổi thành "(mọi kiểu ôn, trừ săn đồ vật)".
11. [x] **Nguồn ảnh: hai thông báo chồng nhau khi chép link.** _(đã sửa 17/12)_
    - Chỗ: `lib/screens/photo_credits_screen.dart` dòng 99.
    - Gợi ý: chỉ hiện SnackBar khi Android dưới 13, vì từ Android 13 hệ thống tự báo "Đã sao chép.".
12. [x] **Màn kết quả Đúng hay Sai trống nửa trên.** _(đã sửa 17/12)_
    - Chỗ: `lib/screens/speed_screen.dart` dòng ~315–340.
    - Gợi ý: căn giữa theo chiều dọc, hoặc thêm điểm kỷ lục cũ để so sánh.
13. [x] **Album: tên dài bị cắt** _(đã sửa 17/12)_ ("Màn hình máy tí…").
    - Chỗ: `lib/screens/album_screen.dart` dòng ~175 (`maxLines: 1`).
    - Gợi ý: cho 2 dòng, hoặc chữ nhỏ hơn.
14. [x] **Album, chủ đề Nội thất: hai ô dùng ảnh trông giống hệt nhau** (ảnh phòng học). _(17/12: không phải lỗi ảnh gói sẵn, xem mục "Đã sửa")_
    - Chưa kiểm tra hai ô đó là từ nào. Cần mở trang Nguồn ảnh để xem hai từ đó có dùng chung một file ảnh không.

#### D. Không phải lỗi, cần Văn quyết

15. [x] **Nút tắt Album** nằm ở hàng nút nhanh của Trang chủ, không nằm trong thẻ "Thử thách hôm nay". Văn muốn giữ chỗ hiện tại hay đưa vào thẻ? _(17/12: Văn chọn giữ nguyên)_

#### Đã sửa ngày 17/12/2026 (Claude, theo yêu cầu "sửa lại các lỗi")

Các mục có **[Văn chọn]**: Claude chọn cách ít rủi ro nhất, không thêm thư viện. Văn muốn cách khác thì báo để đổi.

- **A1 (bàn phím che nút):**
  - Thêm nút gửi ngay trong ô nhập, luôn nằm trên bàn phím.
  - `scrollPadding` 120 để bàn phím mở thì màn cuộn lên cho thấy hàng nút.
  - Nộp bài xong thì tự đóng bàn phím.
  - File: `spell_screen.dart`.
- **A2 (chờ 12 giây):**
  - `online()` không chỉ tra DNS nữa, mà gửi một yêu cầu HEAD tới máy chủ Gemini, tối đa 2,5 giây. Có sóng mà hết data thì sẽ rớt ở bước này.
  - ~~Lượt 1 của Gemini chờ tối đa 8 giây~~. **Đã bỏ lúc 01:4x ngày 17/12**, về lại 12 giây cho cả 2 lượt như trước. Lý do: log trên máy 01:36–01:40 cho thấy Gemini trả lời mất 6,2–8,5 giây. Lần 01:36 bị cắt ở 8 giây nên app ra "Bát đĩa" 66% (nhận diện trên máy) thay vì kết quả Gemini.
  - Không thêm thư viện, dùng `HttpClient` có sẵn của Dart.
  - File: `cloud_vision.dart`.
  - **Chưa thử lại** với 5G hết data.
- **A3 (Ghép cặp 0 lần):**
  - Thêm test chơi trọn 1 lượt Ghép cặp: Thống kê đếm đủ 5 lần. Code ghi và đếm đúng.
  - **Chưa tìm ra vì sao trên máy ghi 0.** Có thể lượt đó chưa nối xong, hoặc đã chơi ở lần mở app khác.
  - Cần thử lại trên máy: chơi 1 lượt rồi mở Thống kê ngay.
- **B4 (Đúng hay Sai):**
  - Điểm = đúng − sai, không âm.
  - Kỷ lục dùng khóa mới `speed_best_v2`, nên kỷ lục cũ 59 điểm (cách tính cũ) không còn hiện.
  - Lượt Đúng hay Sai vẫn đếm trong "Theo kiểu ôn", nhưng không tính vào:
    - mục tiêu ngày;
    - nhiệm vụ thử thách;
    - biểu đồ số từ học mỗi ngày;
    - số từ theo ngôn ngữ;
    - tỉ lệ trả lời đúng.
  - 121 câu đã chơi tối 16/12 vẫn nằm trong dữ liệu, nhưng giờ không còn được cộng vào các con số trên.
- **B5 (nhận diện offline):**
  - Màn kết quả có nhãn "Nhận diện trên máy" khi không dùng Gemini.
  - Album chỉ mở ô khi đã **lưu vào sổ**, không mở khi chỉ chụp. Các ô từng mở do chụp mà chưa lưu sẽ khóa lại.
  - **Chưa chỉnh ngưỡng nhận diện.** Việc này cần bản debug và log `[8b-anh]`.
- **B6 (chữ Việt):**
  - Thêm Tiếng Việt vào "Chữ trên ảnh là".
  - App tự nhận chữ Việt (có từ 2 chữ cái riêng của tiếng Việt như ă, đ, ơ, ư, ạ, ế…) thì chọn nguồn Tiếng Việt, dịch sang Tiếng Anh.
  - Phần "Từ có trong từ điển" tra được theo tên Việt.
  - Gói dịch tiếng Việt phải đã tải.
- **B7 (rung):** Văn chọn giữ như hiện tại (17/12): app tôn trọng cài đặt rung của máy, không thêm thư viện, không đổi code.
- **C8:** Trang chủ ghi "Đã đạt ✓" khi đạt mục tiêu. Vòng ở tab Ôn tập dừng ở 10/10 và ghi thêm "Đã ôn N lượt".
- **C9:** trả lời xong thì dòng gợi ý hiện đủ chữ.
- **C10:** nhãn tỉ lệ đúng đổi thành "(mọi kiểu ôn, trừ săn đồ vật và Đúng hay Sai)".
- **C11:**
  - Từ Android 13 trở lên, app không hiện thông báo riêng nữa (máy đã tự báo "Đã sao chép.").
  - Android cũ hơn vẫn hiện thông báo của app.
  - Thêm lệnh `sdkInt` vào kênh `lens_vocab/system` trong `MainActivity.kt`.
- **C12:** màn kết quả Đúng hay Sai có vòng điểm lớn ở giữa.
- **C13:** tên trong Album hiện tối đa 2 dòng, ô cao hơn một chút.
- **C14:**
  - Đã so 275 ảnh gói sẵn: không có hai từ nào dùng chung file hay chung nguồn.
  - Hai ô giống nhau nhiều khả năng là **ảnh Văn tự chụp**: một tấm có nhiều đồ vật, lưu cả hai từ. Ô trong Album ưu tiên ảnh người dùng chụp.
  - Không sửa.
- **D15:** Văn chọn giữ nguyên chỗ nút Album (17/12), không đổi code.

**Bổ sung tối 17/12 (Văn chọn B4 = "cả hai"):** Đúng hay Sai trả lời sai thì **khóa 2 nút 0,7 giây** (`speed_screen.dart`, `wrongLock`). Lời hướng dẫn trước khi chơi ghi thêm "phải chờ một chút mới bấm tiếp được". Thêm 1 test khóa nút; sửa 2 test cũ cho chờ hết khóa sau câu sai. Sau bổ sung: `fl.cmd analyze` không có lỗi, `fl.cmd test` qua **295/295**.

Kiểm tra (lần sửa đêm 17/12): `fl.cmd analyze` không có lỗi. `fl.cmd test` qua 294/294, gồm 11 test mới trong `test/fixes_1712_test.dart` và vài test cũ cập nhật theo cách tính mới.

**Chưa build, chưa cài, chưa thử lại trên máy.**

#### Sau khi sửa

- Chạy `cmd.exe /c 'D:\DevMobile\fl.cmd analyze'` và `cmd.exe /c 'D:\DevMobile\fl.cmd test'` từ thư mục app. Ghi lại đúng kết quả.
- Build release. Trước và sau khi cài phải kiểm tra versionCode và firstInstallTime (2026-12-14 23:40:42), cài đè bằng `adb install -r`. Không cài bản debug đè lên app thật.
- Thử lại trên máy: A1, A2 (bật 5G hết data), A3, B4, B6, cùng các mục còn "Chưa thử" ở trên.

## Thử lại trên máy ảo, 17/12/2026 tối (Claude tự thao tác)

- **Máy:** máy ảo `datvexe_thu` (Android 37, x86_64). Cài `app-x86_64-release.apk` build lúc 19:03, có đủ các sửa lỗi 17/12. Không đụng vào điện thoại thật.
- **Ảnh test:** 10 ảnh tải từ Wikimedia Commons: cốc, chìa khóa, Rubik, giày, chuột, ly, hũ thủy tinh, 2 biển chữ Việt, 1 biển cấm hút thuốc tiếng Anh. Đã xóa khỏi máy ảo sau khi thử.
- **Mạng:** máy ảo **không vào được internet thật**. Ping được, nhưng không phân giải được tên miền Gemini và cổng 443 không mở. Vì vậy mọi lần nhận diện đều là nhận diện trên máy.
- **Log:** máy ảo này không hiện log `[gemini]`, nên mọi thời gian dưới đây đo bằng màn hình.

| Mục | Kết quả |
|---|---|
| A1 Gõ từ, bàn phím | **Ổn.** Bàn phím mở thì ô nhập, nút gửi trong ô và hàng nút "Gợi ý thêm / Kiểm tra" vẫn nằm trên bàn phím. Nộp bằng nút gửi trong ô được. |
| C9 Gợi ý | **Ổn.** Trả lời đúng xong thì gợi ý hiện đủ "s h e l f". |
| A3 Ghép cặp | **Ổn.** Chơi một lượt (5 cặp, 9,0 giây, sai 0) rồi mở Thống kê: "Ghép cặp 5 lần". Lỗi "0 lần" trên điện thoại vẫn chưa tái hiện được. |
| B4 Đúng hay Sai | **Ổn.** Bấm bừa nút Đúng 485 lần trong 60 giây. App chỉ nhận 128 câu (Đúng 58, Sai 70) vì khóa nút sau câu sai. Ra 0 điểm, không báo kỷ lục. |
| C12 Màn kết quả | **Ổn.** Vòng điểm lớn ở giữa màn. |
| C10 Nhãn tỉ lệ đúng | **Ổn.** "(mọi kiểu ôn, trừ săn đồ vật …)". |
| B5 Nhãn | **Ổn.** Cả 7 lần nhận diện đều có nhãn "Nhận diện trên máy". |
| A2 Mạng | **Chỉ thử được một phần.** Máy ảo không có mạng thật, kết quả ra sau 3,7–5,3 giây, không phải chờ 12 giây. Trường hợp "tra DNS được nhưng không vào được HTTPS" (5G hết data) chưa tái hiện được. |
| B6 Đọc chữ Việt | **Ổn.** Biển "Toàn dân tích cực tham gia phòng cháy, chữa cháy rừng": app tự chọn nguồn Tiếng Việt, dịch sang Tiếng Anh. Đọc dấu gần đúng ("KIM LẦM" thay vì "KIỂM LÂM", "DÂNTÍCH" dính chữ). Biển tiếng Anh (có lẫn tiếng xứ Wales) vẫn chọn Tiếng Anh → Tiếng Việt. Chưa dịch được cả đoạn vì máy ảo chưa có gói dịch tiếng Việt và không tải được. |

**Nhận diện trên máy với ảnh Wikimedia (đúng 3/7):**

| Ảnh | Kết quả | Đúng? |
|---|---|---|
| Chuột máy tính | Chuột máy tính 93% | Đúng |
| Giày | Chiếc giày 88% | Đúng |
| Rubik | Đồ chơi 85% (gợi ý khác: Lego 66%) | Gần đúng. Trên điện thoại từng ra "Bức tường" |
| Chùm chìa khóa | Quần bò 68% (gợi ý khác: Áo khoác 63%, Côn trùng 62%) | Sai |
| Ly thủy tinh | Bát đĩa 78% | Sai (gần) |
| Hũ thủy tinh | Bát đĩa 86% | Sai (gần) |

- Ngưỡng nhận diện vẫn chưa chỉnh: ảnh sai vẫn có độ chính xác 68–86%.
- Chìa khóa vẫn là đồ vật khó nhất (trên điện thoại ra "Bánh xe").
- Ly và hũ đều về "Bát đĩa".

**Ghi nhận thêm:**
- Nút "Chọn ảnh" ở Trang chủ mở màn chụp trước, nên lần đầu app xin quyền **camera**, rồi mới mở trình chọn ảnh. Người chỉ muốn chọn ảnh có ảnh vẫn bị hỏi quyền camera. **Đã sửa tối 17/12:** mở từ "Chọn ảnh" thì app chưa bật camera cho tới khi chọn ảnh xong và rời màn kết quả (hoặc hủy chọn). Mở màn chụp bình thường vẫn bật camera ngay. File: `scan_screen.dart`. Thêm `test/gallery_no_camera_test.dart` (2 test). `fl.cmd analyze`: không có lỗi. `fl.cmd test`: qua **297/297**. Chưa build lại, chưa thử trên máy.

**Chưa thử trên máy ảo:** Album chỉ mở ô khi đã lưu (B5), Mục tiêu "Đã đạt ✓" (C8), nguồn ảnh Android 13 (C11), Gemini khi có mạng thật, rung (B7).

## Đo nhận diện offline, 17/12/2026 (máy ảo)

### Vì sao offline hay sai
1. App dùng 2 mô hình (ML Kit gốc và EfficientNet-Lite4) nhưng so thẳng điểm của chúng. ML Kit gốc hay chắc quá mức với nhãn chung chung, nên "Toy" 95% lấn át kết quả đúng.
2. Nhiều nhãn của Lite4 chưa được nối với từ điển nên bị bỏ phí.

### Đã sửa
- `lib/services/imagenet_map.dart`: nối thêm nhãn Lite4 với từ điển (111 → 499 nhãn). `mergeLabels` hạ điểm ML Kit gốc và cộng điểm khi 2 mô hình cùng ra một từ.
- `lib/services/recognition_tuning.dart`: thêm `baseWeight` 0.7, `baseGenericWeight` 0.5, `baseUnknownWeight` 0.5, `bothModelsBonus` 0.5. Đổi theo thang điểm mới: `minConfidence` 0.55 → 0.45, `objectOverPeople` 0.7 → 0.49, `closeObjects` 0.1 → 0.07.

### Kết quả

| Bộ ảnh | | Đúng | Sai | Không trả lời | Đúng khi báo từ 80% |
|---|---|---|---|---|---|
| 275 ảnh có sẵn trong app | Cũ | 115 (42%) | 157 | 3 | 106/211 |
| | Mới | 150 (55%) | 101 | 24 | 106/130 |
| 354 ảnh Wikimedia | Cũ | 71 | 268 | 15 | 61/206 |
| | Mới | 85 | 183 | 86 | 50/97 |

Đọc bảng này cần nhớ:
- 275 ảnh trong app đã được dùng để chỉnh số, nên kết quả có phần lạc quan.
- 354 ảnh Wikimedia không dùng để chỉnh số, nhưng nhiều ảnh không thật sự chụp đồ vật ghi trong tên. Chỉ dùng để so cũ với mới, không coi là tỉ lệ đúng thật.
- Có 9 ảnh ở mỗi bộ trước đúng, nay không còn đúng.
- Phép đo chỉ tính kết quả của cả ảnh, chưa gồm phần tìm nhiều đồ vật (CN 37).
- **Chưa đo lại trên điện thoại thật**, kể cả 16 ảnh mẫu chụp ngày 15/12.

### Giới hạn còn lại
Khoảng 20 từ trong từ điển chưa có đường ra khi offline lúc bắt đầu đo. Sau khi nối thêm nhãn, vẫn còn các từ như: pin, máy tính bỏ túi, sạc, đũa, lược, chìa khóa, bóng đèn, gương, bút chì, kéo, xà phòng, dập ghim, bàn chải và kem đánh răng, tai nghe, móc áo. Chỉnh ngưỡng không giải quyết được; cần Gemini hoặc mô hình khác.

### Cách đo lại
1. Build `tool/offline_benchmark.dart` (lệnh ghi ở đầu file), cài lên máy ảo rồi mở app. Đây là bản `.test`, không đụng app thật.
2. Lấy `files/offline_benchmark.json` bằng lệnh `adb` ghi ở đầu file. File chứa điểm thô của từng mô hình, nên thử công thức khác mà không phải build lại.

### Cần thử trên máy thật
1. Bật chế độ máy bay, chụp khoảng 10 đồ vật quen thuộc, ghi đúng hay sai và % hiện ra.
2. Tay cầm điện thoại: phải ra "Điện thoại", không ra "Bàn tay".
3. Chụp đồ vật trong danh sách giới hạn ở trên (kéo, chìa khóa): chấp nhận "không nhận ra", ghi lại nếu app báo sai với % cao.
4. Cá nhân → "Thông tin sản phẩm" → "Báo cáo nội dung sai": khi đã điền email, app email phải mở với nội dung có sẵn.

## Màn xin đồng ý gửi ảnh tới Gemini, 17/12/2026

Chưa thử trên máy thật hay máy ảo. Cần bản build có cấu hình Firebase và có mạng:
1. Chụp ảnh lần đầu: hiện "Gửi ảnh tới AI của Google?" trước khi nhận diện. Chữ đọc đủ, 2 nút không bị che, kể cả khi để cỡ chữ lớn.
2. "Đồng ý": kết quả có nhãn "AI trực tuyến"; lần chụp sau không hỏi lại.
3. Cá nhân → tắt "AI trực tuyến (Gemini)": chụp và chạm vào ảnh đều ra kết quả trên máy, log không có dòng `[gemini] luot1`.
4. Bật lại: phải hiện lại màn hỏi, đồng ý xong mới bật.
5. Bấm nút Quay lại khi đang hỏi: ảnh đó nhận diện trên máy, lần chụp sau hỏi lại.
6. Khôi phục bản sao lưu: lựa chọn trên máy này giữ nguyên. Xóa toàn bộ dữ liệu: lần chụp sau hỏi lại.

Khi đăng CH Play: đặt nhóm tuổi người dùng là 18+.
