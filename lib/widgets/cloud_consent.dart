import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../screens/privacy_screen.dart';
import '../services/cloud_vision.dart';
import '../services/vision.dart';
import '../state/app_state.dart';

/// AI trực tuyến, chỉ khi người dùng đã đồng ý gửi ảnh. MỌI chỗ gửi ảnh lên Gemini phải lấy
/// dịch vụ qua hàm này, không dùng thẳng `Services.cloud`.
///
/// Chưa chọn lần nào thì hỏi (Google Play: Prominent Disclosure and Consent). Trả null = chỉ
/// nhận diện trên máy: chưa cấu hình, không đồng ý, hoặc đóng màn hỏi mà chưa chọn (lần sau
/// hỏi lại).
Future<CloudLabelerService?> cloudWithConsent(BuildContext context) async {
  final cloud = ServicesScope.of(context).cloud;
  if (cloud == null) return null;
  final state = AppScope.read(context);
  if (state.cloudConsent == null) await askCloudConsent(context);
  return state.cloudConsent == true ? cloud : null;
}

/// Hiện màn hỏi và lưu lựa chọn. Đóng mà không chọn thì giữ nguyên cài đặt cũ.
Future<void> askCloudConsent(BuildContext context) async {
  final state = AppScope.read(context);
  final agreed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _ConsentDialog(),
  );
  if (agreed != null) state.setCloudConsent(agreed);
}

class _ConsentDialog extends StatelessWidget {
  const _ConsentDialog();

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('cloud-consent'),
    title: const Text('Gửi ảnh tới AI của Google?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Point(
            Icons.cloud_upload_outlined,
            'Để nhận diện chính xác hơn, khi có mạng, ảnh bạn chụp hoặc chọn và vùng ảnh quanh '
            'chỗ bạn chạm sẽ được gửi tới Google Gemini.',
          ),
          const _Point(
            Icons.visibility_outlined,
            'App dùng gói miễn phí nên Google có thể dùng dữ liệu này để cải thiện sản phẩm, và '
            'người của Google có thể đọc dữ liệu đó.',
          ),
          const _Point(
            Icons.no_photography_outlined,
            'Không nên chụp mặt người hoặc giấy tờ cá nhân.',
          ),
          Text(
            'Không đồng ý thì app vẫn nhận diện trên máy, kém chính xác hơn. Bạn đổi lại được '
            'trong tab Cá nhân.',
            style: TextStyle(color: context.muted),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('consent-privacy'),
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const PrivacyScreen())),
              child: const Text('Xem Quyền riêng tư'),
            ),
          ),
        ],
      ),
    ),
    // Ngoài phần cuộn: hai nút luôn nhìn thấy, kể cả máy nhỏ, chữ to.
    actions: [
      SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              key: const Key('consent-agree'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Đồng ý'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('consent-decline'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Chỉ dùng trên máy'),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Brand.teal, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: TextStyle(height: 1.4, color: context.ink)),
        ),
      ],
    ),
  );
}
