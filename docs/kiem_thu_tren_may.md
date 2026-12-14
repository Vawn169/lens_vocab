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
| `minConfidence` | 0.55 | Từ mức này trở lên là "đủ tin cậy": ảnh chụp có kết quả, khung hình quét liên tục được tính phiếu |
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
