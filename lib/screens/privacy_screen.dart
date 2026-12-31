import 'package:material_ui/material_ui.dart';

import '../app.dart';

/// CN 34: chính sách quyền riêng tư. Nội dung khớp với code và manifest gộp của bản build
/// (kiểm tra ở Giai đoạn 6–7a). Sửa quyền hay thư viện thì phải sửa trang này theo.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quyền riêng tư')),
      body: ListView(
        key: const Key('privacy'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: const [
          _Lead(
            'LensVocab cần đăng nhập để dùng và không có máy chủ riêng. '
            'Chỉ thông tin tài khoản được lưu ở Google Firebase; sổ từ và ảnh vẫn nằm trên máy. Nhận diện đồ vật và đọc chữ '
            'chạy ngay trên điện thoại. Riêng khi có mạng và bạn đã đồng ý, ảnh chụp hoặc chọn để nhận diện '
            'được gửi tới AI Gemini của Google để nhận diện chính xác hơn (xem mục "Khi nào app cần mạng").',
          ),
          _Section(
            icon: Icons.verified_user_rounded,
            title: 'Quyền app xin bạn cho phép',
            items: [
              (
                'Camera',
                'Chụp và quét đồ vật, đọc chữ trong ảnh. Xin khi bạn mở màn chụp lần đầu. Từ chối thì vẫn chọn ảnh có sẵn được.',
              ),
              (
                'Micro (ghi âm)',
                'Luyện nói: nghe bạn đọc từ để chấm phát âm. Chỉ xin khi bạn bấm nút micro. App không lưu bản ghi âm.',
              ),
              (
                'Thông báo',
                'Nhắc học mỗi ngày (Android 13 trở lên). Chỉ xin khi bạn bật "Giờ nhắc học".',
              ),
            ],
          ),
          _Section(
            icon: Icons.settings_suggest_rounded,
            title: 'Quyền tự có, không hiện hộp thoại',
            items: [
              (
                'Chạy sau khi khởi động máy (RECEIVE_BOOT_COMPLETED)',
                'Đặt lại lịch nhắc học sau khi bạn khởi động lại điện thoại.',
              ),
              (
                'Rung (VIBRATE)',
                'Do thư viện thông báo thêm vào, dùng khi hiện thông báo nhắc học.',
              ),
              (
                'Truy cập mạng (INTERNET, ACCESS_NETWORK_STATE)',
                'Dùng để đăng nhập, gửi ảnh nhận diện tới AI Gemini khi có mạng và bạn đã đồng ý, và tải gói dịch khi bạn bấm tải. Chi tiết ở mục "Khi nào app cần mạng".',
              ),
              (
                'Giữ máy thức (WAKE_LOCK) và nhận tin Google (c2dm RECEIVE)',
                'Do thư viện firebase-iid đi kèm ML Kit nhận diện đồ vật thêm vào. App không gửi tin nhắn đẩy. App chỉ dùng Firebase để đăng nhập và gọi AI Gemini (mục "Khi nào app cần mạng").',
              ),
              (
                'Ghi / đọc bộ nhớ ngoài',
                'Quyền ghi do thư viện camera thêm vào (chỉ Android 9 trở xuống); quyền đọc do công cụ build tự thêm kèm. App không bao giờ hỏi xin hai quyền này nên chúng không được cấp. Ảnh lưu trong thư mục riêng của app; chọn ảnh có sẵn dùng trình chọn ảnh của hệ thống.',
              ),
            ],
          ),
          _Section(
            icon: Icons.sd_storage_rounded,
            title: 'Dữ liệu lưu ở đâu',
            items: [
              (
                'Sổ từ, lịch sử quét, kết quả ôn tập, cài đặt',
                'File cơ sở dữ liệu lens_vocab.db trong bộ nhớ riêng của app. Gồm cả ghi chú, từ yêu thích, huy hiệu và mục tiêu hằng ngày. Mỗi tài khoản có một file và một thư mục ảnh riêng trên máy này.',
              ),
              (
                'Tài khoản',
                'Email, mã tài khoản, thời điểm đăng nhập, và tên, ảnh đại diện nếu dùng Google, lưu ở Firebase Authentication của Google để nhận ra bạn. Mật khẩu do Firebase giữ ở dạng đã mã hóa, nhà phát triển không xem được. Sổ từ và ảnh không được gửi lên theo tài khoản.',
              ),
              (
                'Ảnh bạn chụp',
                'Thư mục photos trong bộ nhớ riêng của app. App khác không đọc được.',
              ),
              (
                'Ảnh chụp để đọc chữ',
                'Xóa ngay sau khi đọc xong, không lưu lại.',
              ),
              (
                'File CSV khi xuất sổ từ',
                'Tạo tạm trong bộ nhớ đệm, xóa sau khi chia sẻ. File chỉ rời máy khi bạn tự chọn app để gửi.',
              ),
              (
                'File sao lưu (.lvbak)',
                'Chứa toàn bộ dữ liệu và ảnh, không mã hóa. Tạo tạm trong bộ nhớ đệm rồi xóa sau khi chia sẻ; file chỉ rời máy khi bạn tự chọn nơi gửi. Khi khôi phục, app chép tạm file bạn chọn vào bộ nhớ đệm rồi xóa sau khi xong.',
              ),
              (
                'Gói dịch, giọng đọc',
                'Do Google ML Kit và Android quản lý trên máy.',
              ),
              (
                'Sao lưu của Android',
                'Dữ liệu của app không được Android tự sao lưu lên tài khoản Google hay tự chuyển sang máy mới. Muốn chuyển máy thì dùng Cá nhân → "Sao lưu / khôi phục": app tạo 1 file sao lưu, bạn tự chọn nơi gửi file đó.',
              ),
            ],
          ),
          _Section(
            icon: Icons.wifi_rounded,
            title: 'Khi nào app cần mạng',
            items: [
              (
                'Đăng nhập',
                'Chỉ khi bạn đăng nhập, tạo tài khoản, đặt lại mật khẩu hoặc xóa tài khoản. Đã đăng nhập rồi thì mở app không cần mạng.',
              ),
              (
                'Nhận diện bằng AI trực tuyến (Gemini)',
                'App hỏi bạn trước khi gửi ảnh lần đầu. Nếu bạn đồng ý, khi có mạng, mỗi ảnh bạn chụp hoặc chọn để nhận diện, và vùng ảnh quanh chỗ bạn chạm trên màn kết quả, được gửi qua Firebase tới AI Gemini của Google; khi đó app chỉ dùng Gemini, không nhận diện trên máy. Gemini trả về tên; đồ vật chưa có trong từ điển thì Gemini tạo thêm từ mới (tên và bản dịch, lưu trong máy cùng sổ từ, ghi rõ "do AI tạo, chưa kiểm chứng"). Kết quả có nhãn "AI trực tuyến". Mất mạng thì app nhận diện trên máy, không gửi ảnh đi. Mạng chậm (quá 12 giây) hoặc hết lượt thì app cũng chuyển sang nhận diện trên máy, nhưng ảnh có thể đã được gửi. Quét liên tục luôn chạy trên máy. Ở gói miễn phí, Google có thể dùng dữ liệu gửi lên để cải thiện sản phẩm của họ, và người của Google có thể đọc dữ liệu gửi lên. Không nên chụp mặt người hoặc giấy tờ cá nhân. Bạn có thể tắt bất cứ lúc nào ở Cá nhân → "AI trực tuyến (Gemini)"; khi tắt, app chỉ nhận diện trên máy.',
              ),
              (
                'Tải gói dịch',
                'Chỉ khi bạn bấm tải trong "Dữ liệu ngoại tuyến" (khoảng 30 MB mỗi ngôn ngữ, nên dùng Wi-Fi). Dịch xong thì chạy trên máy.',
              ),
              (
                'Nhận giọng nói trực tuyến',
                'Mặc định app nhận giọng nói trên máy. Chỉ khi máy thiếu gói và bạn bấm cho phép dùng trực tuyến, giọng nói mới được gửi tới dịch vụ nhận giọng nói của Google.',
              ),
              (
                'Tải giọng đọc',
                'Làm trong Cài đặt của Android, không phải trong app.',
              ),
              (
                'Mô hình tìm đồ vật',
                'Mô hình tìm nhiều đồ vật trong một ảnh có thể được tải về qua Google Play services khi máy có mạng. Ảnh vẫn được xử lý trên máy, không gửi đi. Khi chưa có mô hình, app vẫn nhận diện như bình thường, chỉ chưa khoanh từng đồ vật.',
              ),
              (
                'Thư viện của Google',
                'ML Kit và Google Play services tự gửi số liệu kỹ thuật về Google: đời máy, phiên bản Android và app, mã lần cài đặt, tốc độ xử lý, số lần dùng, lỗi. Theo tài liệu của Google, ảnh và kết quả nhận diện của ML Kit không nằm trong đó. Firebase App Check còn gửi thông tin xác thực app và thiết bị để chặn việc dùng trái phép.',
              ),
            ],
          ),
          _Section(
            icon: Icons.delete_sweep_rounded,
            title: 'Cách xóa dữ liệu',
            items: [
              (
                'Từng mục',
                'Xóa từ trong Chi tiết từ; vuốt để xóa từng lượt trong Lịch sử quét.',
              ),
              (
                'Toàn bộ',
                'Cá nhân → "Xóa toàn bộ dữ liệu": xóa sổ từ, ảnh, lịch sử, kết quả ôn tập và cài đặt của sổ đang mở. Sổ của tài khoản khác trên máy và bản thân tài khoản vẫn còn.',
              ),
              (
                'Tài khoản',
                'Đăng nhập rồi vào Cá nhân → "Xóa tài khoản": xóa hẳn tài khoản ở Firebase cùng sổ từ và ảnh của tài khoản đó trên máy.',
              ),
              ('Gói dịch', 'Cá nhân → Dữ liệu ngoại tuyến → xóa từng gói.'),
              ('Gỡ app', 'Android xóa hết dữ liệu của app khi bạn gỡ cài đặt.'),
              (
                'Thu hồi quyền',
                'Cài đặt Android → Ứng dụng → LensVocab → Quyền.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Lead extends StatelessWidget {
  const _Lead(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Brand.teal.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.shield_rounded, color: Brand.teal),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: context.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.items,
  });

  final IconData icon;
  final String title;
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Brand.blue, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (final (head, body) in items)
                    ListTile(
                      dense: true,
                      title: Text(
                        head,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(body),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
