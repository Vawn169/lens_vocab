import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../services/vision.dart';
import '../widgets/common.dart';

const appVersion = '1.0.0';

/// Email công khai nhận báo cáo (người dùng nhìn thấy được).
/// Để trống thì nút báo cáo chỉ chép nội dung.
const supportEmail = 'vannguyen989308380@gmail.com';

/// Các loại báo cáo người dùng chọn được.
const reportKinds = [
  'Nhận diện sai đồ vật',
  'Bản dịch hoặc câu ví dụ sai',
  'Nội dung AI phản cảm, không phù hợp',
  'Lỗi khác của app',
];

/// Nội dung báo cáo gửi đi: chỉ có loại, phần người dùng tự viết và phiên bản app.
String reportBody(String kind, String detail) =>
    'Loại: $kind\nMô tả: ${detail.trim()}\n\nLensVocab $appVersion';

/// Thông tin sản phẩm: app là gì, AI được dùng thế nào, giới hạn của AI, và báo cáo nội dung sai.
class ProductInfoScreen extends StatelessWidget {
  const ProductInfoScreen({super.key, this.email = supportEmail});

  final String email;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thông tin sản phẩm')),
      body: ListView(
        key: const Key('product-info'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              const AppLogo(size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LensVocab',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: context.ink,
                      ),
                    ),
                    Text(
                      'Phiên bản $appVersion · đồ án môn Lập trình di động',
                      style: TextStyle(color: context.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _InfoCard(
            icon: Icons.center_focus_strong_rounded,
            title: 'App làm gì',
            text:
                'Học từ vựng nhiều thứ tiếng qua nhận diện đồ vật bằng camera: chụp, xem tên, '
                'nghe phát âm, lưu vào sổ từ rồi ôn lại.',
          ),
          const _InfoCard(
            icon: Icons.auto_awesome_rounded,
            title: 'App dùng AI thế nào',
            text:
                'Khi có mạng và bạn đã đồng ý, ảnh bạn chụp hoặc chọn được gửi tới AI Gemini của '
                'Google. Kết quả này có nhãn "AI trực tuyến". Gặp đồ vật chưa có trong từ điển, '
                'Gemini tạo từ mới và app ghi rõ là do AI tạo.\n\n'
                'Khi không có mạng hoặc bạn tắt AI trực tuyến trong tab Cá nhân, app nhận diện '
                'ngay trên điện thoại và không gửi ảnh đi.',
          ),
          const _InfoCard(
            icon: Icons.error_outline_rounded,
            title: 'AI có thể sai',
            text:
                'Tên đồ vật, bản dịch và câu ví dụ có thể chưa đúng. Nhận diện không có mạng kém '
                'chính xác hơn. Phần lớn bản dịch do AI soạn và chưa được người bản ngữ kiểm '
                'chứng. Bạn nên đối chiếu lại khi dùng cho việc quan trọng, và tránh chụp người, '
                'giấy tờ hay thông tin cá nhân.',
          ),
          const SizedBox(height: 4),
          FilledButton.icon(
            key: const Key('report-ai'),
            onPressed: () => _report(context),
            icon: const Icon(Icons.flag_outlined),
            label: const Text('Báo cáo nội dung sai'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('open-licenses'),
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'LensVocab',
              applicationVersion: appVersion,
            ),
            icon: const Icon(Icons.description_outlined),
            label: const Text('Giấy phép phần mềm'),
          ),
          const SizedBox(height: 16),
          // Điều khoản Gemini API: người dùng từ 18 tuổi. Phải khớp với chính sách và Play Console.
          Text(
            'Ứng dụng dành cho người từ 18 tuổi trở lên.',
            key: const Key('age-note'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: context.muted),
          ),
        ],
      ),
    );
  }

  Future<void> _report(BuildContext context) async {
    final settings = ServicesScope.of(context).settings;
    final messenger = ScaffoldMessenger.of(context);
    final body = await showDialog<String>(
      context: context,
      builder: (_) => const _ReportDialog(),
    );
    if (body == null) return;
    if (email.isNotEmpty &&
        await settings.composeEmail(
          to: email,
          subject: 'Báo cáo LensVocab',
          body: body,
        )) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: body));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            email.isEmpty
                ? 'Đã chép nội dung báo cáo'
                : 'Máy chưa có app email. Đã chép nội dung, bạn gửi tới $email nhé',
          ),
        ),
      );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Brand.teal),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(text, style: TextStyle(height: 1.45, color: context.ink)),
        ],
      ),
    ),
  );
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _detail = TextEditingController();
  String _kind = reportKinds.first;

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Báo cáo nội dung sai'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, k) in reportKinds.indexed)
            ListTile(
              key: Key('report-kind-$i'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              selected: k == _kind,
              leading: Icon(
                k == _kind
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
              ),
              title: Text(k),
              onTap: () => setState(() => _kind = k),
            ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('report-detail'),
            controller: _detail,
            maxLines: 3,
            maxLength: 500,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Từ hoặc nội dung nào sai?',
              helperText: 'Ảnh của bạn không được gửi kèm.',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Hủy'),
      ),
      FilledButton(
        key: const Key('report-send'),
        onPressed: _detail.text.trim().isEmpty
            ? null
            : () => Navigator.of(context).pop(reportBody(_kind, _detail.text)),
        child: const Text('Tiếp tục'),
      ),
    ],
  );
}
