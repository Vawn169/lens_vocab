# Chính sách quyền riêng tư – LensVocab

> **BẢN NHÁP do Claude soạn ngày 17/12/2026 cho Văn duyệt. Chưa công bố.**
> Nội dung dựa trên code hiện tại (`pubspec.yaml`, `AndroidManifest.xml`, `lib/screens/privacy_screen.dart`, `lib/services/cloud_vision.dart`, `lib/services/speech.dart`).
> Trước khi đăng, Văn cần:
> 1. Thay `[NGÀY ĐĂNG]` bằng ngày công bố (email liên hệ đã điền 17/12/2026).
> 2. Đọc lại mục "Cần Văn kiểm tra" ở cuối file.
> 3. Đặt nội dung lên một trang web công khai (GitHub Pages, Google Sites…) rồi dán link vào Play Console.
> Phần trong khung trích dẫn này không đưa lên trang công khai.

**Áp dụng cho:** ứng dụng Android LensVocab (`com.lensvocab.app`)
**Nhà phát triển:** Nguyễn Minh Văn (cá nhân)
**Liên hệ:** vannguyen989308380@gmail.com
**Ngày hiệu lực:** [NGÀY ĐĂNG]

---

## Tiếng Việt

### 1. Tóm tắt
- LensVocab **cần đăng nhập để dùng** và không có máy chủ riêng. Thông tin tài khoản (email, mã tài khoản) được lưu ở Firebase Authentication của Google.
- Dữ liệu học (sổ từ, lịch sử, ảnh, kết quả ôn tập) **chỉ lưu trên điện thoại của bạn**.
- Khi có mạng và **bạn đã đồng ý**, **ảnh bạn chụp hoặc chọn để nhận diện được gửi tới AI Gemini của Google** (qua Firebase) để nhận diện chính xác hơn. Khi mất mạng hoặc bạn không đồng ý, ảnh được nhận diện ngay trên máy và không được gửi đi.
- App **không có quảng cáo**, không bán dữ liệu, không dùng dữ liệu để theo dõi bạn.

### 2. Quyền ứng dụng xin
| Quyền | Dùng để | Khi nào xin |
|---|---|---|
| Camera | Chụp, quét đồ vật, đọc chữ trong ảnh | Lần đầu mở camera. Từ chối vẫn chọn ảnh có sẵn được |
| Micro | Luyện nói: nghe bạn đọc từ để chấm phát âm. **Không lưu bản ghi âm** | Khi bạn bấm nút micro |
| Thông báo | Nhắc học mỗi ngày (Android 13 trở lên) | Khi bạn bật "Giờ nhắc học" |

Ngoài ra còn một số quyền do hệ thống hoặc thư viện tự thêm, không hiện hộp thoại:
- Chạy sau khi khởi động máy, để đặt lại lịch nhắc học.
- Rung, dùng cho thông báo.
- Truy cập mạng.

Chọn ảnh có sẵn dùng **trình chọn ảnh của Android**, nên app chỉ thấy đúng ảnh bạn chọn.

### 3. Dữ liệu lưu trên máy
- Sổ từ, ghi chú, từ yêu thích, lịch sử quét, kết quả ôn tập, huy hiệu, mục tiêu và cài đặt nằm trong cơ sở dữ liệu ở **bộ nhớ riêng của app**.
- Ảnh bạn chụp nằm trong thư mục riêng của app. App khác không đọc được.
- **Ảnh chụp để đọc chữ bị xóa ngay** sau khi đọc xong.
- Dữ liệu của app **không được Android tự sao lưu** lên tài khoản Google.
- File xuất sổ từ (CSV) và file sao lưu (.lvbak) chỉ rời máy khi **bạn tự chọn** nơi gửi. **File sao lưu không được mã hóa**, bạn nên cất ở nơi an toàn.

### 4. Dữ liệu gửi ra ngoài
**a) Nhận diện bằng AI trực tuyến (Google Gemini qua Firebase AI Logic)**
- App hỏi bạn trước khi gửi ảnh lần đầu. Bạn chọn "Chỉ dùng trên máy" thì app không gửi ảnh nào. **Bạn có thể tắt hoặc bật lại bất cứ lúc nào** ở Cá nhân → "AI trực tuyến (Gemini)".
- Tính năng này dành cho người **từ 18 tuổi trở lên**, theo điều khoản Gemini API.
- Nếu bạn đã đồng ý, khi có mạng, mỗi ảnh bạn chụp hoặc chọn để nhận diện được gửi tới Gemini, kèm một câu lệnh văn bản. Nếu bạn chạm vào một vùng trên màn kết quả, vùng ảnh quanh chỗ chạm cũng được gửi.
- Gemini trả về tên đồ vật, và có thể tạo từ mới. Từ mới được ghi rõ "do AI tạo, chưa kiểm chứng".
- Kết quả trực tuyến có nhãn "AI trực tuyến". Khi mất mạng, app nhận diện trên máy và không gửi ảnh đi. Khi mạng chậm hoặc hết lượt, app cũng chuyển sang nhận diện trên máy, nhưng ảnh có thể đã được gửi.
- App không gửi kèm tên, email hay danh bạ của bạn. Ảnh chỉ chứa những gì nằm trong khung hình, nên **bạn không nên chụp mặt người, giấy tờ hoặc thông tin cá nhân**.
- Dữ liệu này do Google xử lý theo chính sách của Google: [Chính sách quyền riêng tư của Google](https://policies.google.com/privacy) và [điều khoản Gemini API](https://ai.google.dev/gemini-api/terms). Với gói miễn phí của Gemini API, **Google có thể dùng dữ liệu gửi lên để cải thiện sản phẩm của họ, và người của Google có thể đọc dữ liệu đó**.

**b) Firebase App Check**
- Để chặn việc dùng trái phép, app dùng Firebase App Check (Play Integrity). Dịch vụ này gửi thông tin xác thực thiết bị và ứng dụng tới Google. Thông tin đó không chứa ảnh hay dữ liệu học của bạn.

**c) Tài khoản (bắt buộc)**
- Bạn đăng nhập bằng Google hoặc email và mật khẩu. Firebase Authentication của Google lưu email, mã tài khoản, thời điểm tạo và đăng nhập; nếu dùng Google thì thêm tên và ảnh đại diện. Dữ liệu này chỉ dùng để nhận ra bạn và gửi thư đặt lại mật khẩu.
- Nhà phát triển xem được email trong trang quản lý Firebase, nhưng **không xem được mật khẩu**.
- Sổ từ, ảnh và kết quả học **không** được gửi lên theo tài khoản, chỉ nằm trên điện thoại.

**d) Tải về**
- Gói dịch ngôn ngữ (Google ML Kit) chỉ tải khi bạn bấm tải. Dịch xong thì chạy trên máy.
- Mô hình tìm đồ vật có thể được tải qua Google Play services. Ảnh vẫn được xử lý trên máy.

**đ) Nhận giọng nói**
- Mặc định app nhận giọng nói **trên máy**. Chỉ khi máy thiếu gói và bạn đồng ý dùng chế độ trực tuyến thì giọng nói mới được gửi tới dịch vụ nhận giọng nói của Google.

**e) Thông tin chẩn đoán**
- Thư viện Google ML Kit và Google Play services tự gửi số liệu kỹ thuật về Google: đời máy, phiên bản Android và app, mã lần cài đặt (không nhằm nhận ra bạn), tốc độ xử lý, số lần dùng, lỗi. Dữ liệu được mã hóa khi truyền. Ảnh và kết quả nhận diện của ML Kit không nằm trong đó ([tài liệu của Google](https://developers.google.com/ml-kit/android-data-disclosure)).

### 5. Chia sẻ và bán dữ liệu
Ngoài thông tin tài khoản ở mục 4, nhà phát triển **không thu thập** dữ liệu cá nhân của bạn. Nhà phát triển **không bán và không chia sẻ** dữ liệu với bên thứ ba. Ngoại lệ duy nhất là các dịch vụ của Google ở mục 4, chỉ hoạt động khi bạn dùng tính năng tương ứng.

### 6. Độ tuổi
LensVocab dành cho người dùng **từ 18 tuổi trở lên** và không hướng tới trẻ em hay người dưới 18 tuổi.

### 7. Xóa dữ liệu và quyền của bạn
- Xóa từng từ trong Chi tiết từ, hoặc vuốt để xóa từng lượt trong Lịch sử quét.
- **Cá nhân → "Xóa toàn bộ dữ liệu"** xóa sổ từ, ảnh, lịch sử, kết quả ôn tập và cài đặt.
- Gỡ cài đặt app thì Android xóa toàn bộ dữ liệu của app.
- Thu hồi quyền: Cài đặt Android → Ứng dụng → LensVocab → Quyền.
- **Xóa tài khoản:** đăng nhập, vào **Cá nhân → "Xóa tài khoản"**. App xóa tài khoản ở Firebase cùng sổ từ và ảnh của tài khoản đó trên máy. Đã gỡ app thì gửi yêu cầu từ chính email đã đăng ký tới địa chỉ ở mục 9.
- Dữ liệu đã gửi tới Google do Google quản lý theo chính sách của họ.

### 8. Thay đổi chính sách
Khi chính sách thay đổi, bản mới sẽ được đăng tại trang này kèm ngày hiệu lực mới.

### 9. Liên hệ
Mọi câu hỏi về quyền riêng tư, xin gửi về: vannguyen989308380@gmail.com

---

## English

### 1. Summary
- LensVocab **requires you to sign in** and has no server of its own. Your account details (email, account ID) are stored in Google's Firebase Authentication.
- Your learning data (word book, history, photos, review results) is **stored only on your phone**.
- When you are online and **have agreed to it**, **photos you take or pick for recognition are sent to Google's Gemini AI** (via Firebase) for more accurate recognition. When you are offline or have not agreed, recognition runs on the device and no photo is sent.
- No ads, no sale of data, no tracking.

### 2. Permissions
- **Camera:** take photos, scan objects, read text. Requested the first time the camera opens.
- **Microphone:** speaking practice (pronunciation scoring). **Recordings are not stored.** Requested when you tap the mic button.
- **Notifications:** daily study reminder (Android 13+). Requested when you turn on the reminder.
- **Permissions added by the system or libraries, with no prompt:** run after boot (to reschedule reminders), vibrate, network access.
- Picking an existing photo uses the Android system photo picker, so the app only sees the photo you choose.

### 3. Data stored on your device
- The word book, notes, favorites, scan history, review results, badges, goals and settings are kept in the app's private database.
- Photos are kept in the app's private folder.
- Photos taken for text reading are deleted right after reading.
- App data is **not** included in Android auto-backup.
- CSV exports and backup files (.lvbak) leave the device only when **you** choose where to send them. **Backup files are not encrypted.**

### 4. Data sent off the device
**a) Online AI recognition (Google Gemini via Firebase AI Logic)**
- The app asks you before sending the first photo. If you choose on-device only, no photo is sent. **You can turn this off or on at any time** in Profile → "AI trực tuyến (Gemini)" (online AI).
- This feature is for users **aged 18 and over**, as required by the Gemini API terms.
- If you have agreed, when online, each photo you take or pick for recognition (and the area around the spot you tap on the result screen) is sent to Gemini with a text prompt.
- Gemini returns the object name and may create a new word, marked "AI-generated, unverified".
- Online results carry an "online AI" label. When offline, recognition runs on the device and no photo is sent. If the connection is slow or the quota runs out, the app also falls back to the device, but the photo may already have been sent.
- No name, email or contacts are attached. A photo contains whatever is in the frame, so **please do not photograph people's faces, identity documents or personal information**.
- Google processes this data under its own terms: [Google Privacy Policy](https://policies.google.com/privacy) and [Gemini API Terms](https://ai.google.dev/gemini-api/terms). **On the free tier of the Gemini API, Google may use submitted data to improve its products, and human reviewers may read it.**

**b) Firebase App Check:** device and app attestation data is sent to Google (Play Integrity) to prevent abuse. It contains no photos or learning data.

**c) Account (required):** you sign in with Google or with an email and password. Google's Firebase Authentication stores your email, account ID, creation and sign-in times, plus your name and profile picture if you use Google. This is used only to identify you and to send password reset emails. The developer can see your email in the Firebase console but **cannot see your password**. Your word book, photos and results are **not** uploaded with the account.

**d) Downloads:** translation packs (Google ML Kit) are downloaded only when you tap download; the object detection model may be downloaded via Google Play services. Processing stays on the device.

**e) Speech recognition:** on-device by default. Audio is sent to Google's speech service only if the device lacks the offline pack and you allow online recognition.

**f) Diagnostics:** Google ML Kit and Google Play services send technical data to Google: device model, Android and app versions, a per-installation identifier (not intended to identify you), performance, usage events and errors. It is encrypted in transit. Photos and ML Kit results are not included ([Google's documentation](https://developers.google.com/ml-kit/android-data-disclosure)).

### 5. Sharing and sale
Apart from the account details in section 4, the developer does **not collect** your personal data, and does **not sell or share** it with third parties. The only exception is the Google services in section 4, used only when you use the related feature.

### 6. Age
LensVocab is intended for users **aged 18 and over** and is not directed at children or anyone under 18.

### 7. Deleting data and your choices
- Delete single words in Word details, or swipe to delete scan history entries.
- **Profile → "Delete all data"** removes the word book, photos, history, review results and settings.
- Uninstalling the app removes all of its data.
- Revoke permissions in Android Settings → Apps → LensVocab → Permissions.
- **Delete your account:** sign in, then Profile → "Xóa tài khoản" (Delete account). This removes the Firebase account and that account's word book and photos on the device. If you have uninstalled the app, send a request from your registered email to the address in section 9.
- Data sent to Google is handled under Google's policies.

### 8. Changes
Updates will be posted on this page with a new effective date.

### 9. Contact
vannguyen989308380@gmail.com

---

> **Cần Văn kiểm tra trước khi đăng** (không đưa phần này lên trang công khai)
> 1. **Gói Gemini:** log ngày 16/12 ghi "Gemini Developer API". Nếu Văn chuyển sang Vertex AI hoặc gói trả phí, câu "Google có thể dùng dữ liệu để cải thiện sản phẩm" có thể không còn đúng, cần sửa lại.
> 2. **App Check:** code có gọi `FirebaseAppCheck.activate` (`cloud_vision.dart:322`) và chọn Play Integrity theo cấu hình `CloudConfig.appCheck`. Claude không đọc file cấu hình nên **chưa xác nhận** bản release đang bật Play Integrity. Nếu không bật thì bỏ mục 4b.
> 3. **Nhãn "AI trực tuyến"** trên màn kết quả: lấy theo nội dung màn Quyền riêng tư trong app. Trong buổi thử 16/12, Claude không thấy nhãn này vì lần nào Gemini cũng lỗi.
> 4. **Số liệu kỹ thuật của ML Kit:** đã đối chiếu với tài liệu của Google ngày 17/12/2026 (ML Kit xử lý ảnh trên máy, chỉ gửi số liệu kỹ thuật). Phải khai trong Data safety: thông tin chẩn đoán, hoạt động trong app, mã thiết bị hoặc mã khác.
> 5. **Mục An toàn dữ liệu (Data safety) trên Play Console phải khớp với chính sách này.** Gợi ý khai:
>    - Có thu thập "Ảnh" (Photos), chọn "không bắt buộc" vì người dùng tắt được. Mục đích: chức năng của ứng dụng. KHÔNG chọn "xử lý tạm thời" (ephemeral): ở gói miễn phí Google có thể giữ và dùng dữ liệu. Nên khai cả "chia sẻ" cho an toàn, vì Google có thể dùng ảnh cho mục đích của họ. Mã hóa khi truyền.
>    - Âm thanh: app có chế độ nhận giọng nói trực tuyến khi người dùng cho phép, nên khai, chọn "không bắt buộc".
>    - Cách khai cụ thể Văn đối chiếu với hướng dẫn của Google khi điền.
> 6. **Độ tuổi:** chính sách ghi 18+ theo điều khoản Gemini API. **Khi đăng CH Play, đặt nhóm tuổi người dùng ("Đối tượng mục tiêu") là 18+.** Đã đọc điều khoản Gemini API bản hiệu lực 23/03/2026 (đọc ngày 17/12/2026): người dùng API từ 18 tuổi; không dùng trong app hướng tới hoặc dễ có người dưới 18 tuổi dùng. App học từ vựng vẫn có rủi ro ở ý thứ hai dù đã ghi 18+.
