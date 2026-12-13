/// Chọn file sao lưu để khôi phục (CN 33). Bản thật mở trình chọn file của Android qua kênh
/// tự viết trong MainActivity.kt, không cần thư viện mới.
abstract interface class BackupFileService {
  /// Trả về đường dẫn bản sao của file đã chọn (trong thư mục tạm của app),
  /// null nếu người dùng hủy.
  Future<String?> pickBackupFile();
}
