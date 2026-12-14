# google_mlkit_text_recognition tham chiếu tới các bộ đọc chữ Trung/Devanagari/Nhật/Hàn,
# nhưng app chỉ dùng bộ Latin mặc định (TextRecognizer() trong device_services.dart)
# nên các lớp này không được đóng gói. Bỏ qua cảnh báo để R8 build được bản release.
# (Luật do Android Gradle plugin tự sinh trong build/app/outputs/mapping/release/missing_rules.txt)
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions

# ML Kit khởi tạo các "registrar" bằng phản chiếu (gọi theo tên lúc chạy). R8 không thấy
# chỗ gọi nên xóa hàm khởi tạo, làm plugin ML Kit không đăng ký được ở bản release
# (log trên máy thật 14/12: MissingPluginException vision#startImageLabelDetector,
# NoSuchMethodException ...Registrar.<init>). Giữ nguyên các lớp này.
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
-keep class com.google.mlkit.** { *; }
-keep class com.google_mlkit_** { *; }
