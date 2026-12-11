import 'package:material_ui/material_ui.dart';

/// Ngôn ngữ có thể học. [code] dùng làm khóa trong bảng từ.
class Language {
  const Language(this.code, this.name, this.short, this.color);

  final String code;
  final String name;
  final String short;
  final Color color;
}

const languages = <Language>[
  Language('en', 'Tiếng Anh', 'EN', Color(0xFF1C7ED6)),
  Language('ja', 'Tiếng Nhật', 'JA', Color(0xFFE03131)),
  Language('ko', 'Tiếng Hàn', 'KO', Color(0xFF7048E8)),
  Language('zh', 'Tiếng Trung', 'ZH', Color(0xFFF08C00)),
  Language('fr', 'Tiếng Pháp', 'FR', Color(0xFF1098AD)),
  Language('de', 'Tiếng Đức', 'DE', Color(0xFF495057)),
  Language('es', 'Tiếng Tây Ban Nha', 'ES', Color(0xFFD6336C)),
];

/// Ngôn ngữ mặc định khi mới cài app.
const defaultLangs = ['en', 'ja', 'ko'];

Language languageOf(String code) => languages.firstWhere((l) => l.code == code);

/// Tên của đồ vật trong một ngôn ngữ, kèm phiên âm (nếu có).
class Term {
  const Term(this.text, [this.reading]);

  final String text;
  final String? reading;
}
