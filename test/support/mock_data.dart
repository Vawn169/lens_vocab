import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/language.dart';
import 'package:lens_vocab/data/word.dart';

/// Dữ liệu mẫu cũ (8 đồ vật), CHỈ dùng cho test. App thật đọc `assets/data/tu_dien.json`.

const mockWords = <Word>[
  Word(
    id: 'cup',
    topic: 'kitchen',
    emoji: '☕',
    vi: 'Cái cốc',
    terms: {
      'en': Term('cup', '/kʌp/'),
      'ja': Term('カップ', 'kappu'),
      'ko': Term('컵', 'keop'),
      'zh': Term('杯子', 'bēizi'),
      'fr': Term('la tasse'),
      'de': Term('die Tasse'),
      'es': Term('la taza'),
    },
    example: 'I drink coffee from a cup every morning.',
    exampleVi: 'Mỗi sáng tôi uống cà phê bằng cốc.',
    alternatives: ['plant', 'book'],
  ),
  Word(
    id: 'apple',
    topic: 'food',
    emoji: '🍎',
    vi: 'Quả táo',
    terms: {
      'en': Term('apple', '/ˈæp.əl/'),
      'ja': Term('りんご', 'ringo'),
      'ko': Term('사과', 'sagwa'),
      'zh': Term('苹果', 'píngguǒ'),
      'fr': Term('la pomme'),
      'de': Term('der Apfel'),
      'es': Term('la manzana'),
    },
    example: 'She eats an apple after lunch.',
  ),
  Word(
    id: 'laptop',
    topic: 'electronics',
    emoji: '💻',
    vi: 'Máy tính xách tay',
    terms: {
      'en': Term('laptop', '/ˈlæp.tɒp/'),
      'ja': Term('ノートパソコン', 'nōto pasokon'),
      'ko': Term('노트북', 'noteubuk'),
      'zh': Term('笔记本电脑', 'bǐjìběn diànnǎo'),
      'fr': Term('l’ordinateur portable'),
      'de': Term('der Laptop'),
      'es': Term('el portátil'),
    },
    example: 'My laptop is on the desk.',
  ),
  Word(
    id: 'chair',
    topic: 'furniture',
    emoji: '🪑',
    vi: 'Cái ghế',
    terms: {
      'en': Term('chair', '/tʃeər/'),
      'ja': Term('椅子', 'isu'),
      'ko': Term('의자', 'uija'),
      'zh': Term('椅子', 'yǐzi'),
      'fr': Term('la chaise'),
      'de': Term('der Stuhl'),
      'es': Term('la silla'),
    },
    example: 'Please sit on this chair.',
  ),
  Word(
    id: 'plant',
    topic: 'other',
    emoji: '🪴',
    vi: 'Cây cảnh',
    terms: {
      'en': Term('plant', '/plɑːnt/'),
      'ja': Term('植物', 'shokubutsu'),
      'ko': Term('식물', 'sikmul'),
      'zh': Term('植物', 'zhíwù'),
      'fr': Term('la plante'),
      'de': Term('die Pflanze'),
      'es': Term('la planta'),
    },
    example: 'Water the plant twice a week.',
  ),
  Word(
    id: 'backpack',
    topic: 'study',
    emoji: '🎒',
    vi: 'Ba lô',
    terms: {
      'en': Term('backpack', '/ˈbæk.pæk/'),
      'ja': Term('リュック', 'ryukku'),
      'ko': Term('배낭', 'baenang'),
      'zh': Term('背包', 'bēibāo'),
      'fr': Term('le sac à dos'),
      'de': Term('der Rucksack'),
      'es': Term('la mochila'),
    },
    example: 'He puts his books in his backpack.',
  ),
  Word(
    id: 'phone',
    topic: 'electronics',
    emoji: '📱',
    vi: 'Điện thoại',
    terms: {
      'en': Term('phone', '/fəʊn/'),
      'ja': Term('携帯電話', 'keitai denwa'),
      'ko': Term('휴대폰', 'hyudaepon'),
      'zh': Term('手机', 'shǒujī'),
      'fr': Term('le téléphone'),
      'de': Term('das Handy'),
      'es': Term('el teléfono'),
    },
    example: 'My phone is ringing.',
  ),
  Word(
    id: 'book',
    topic: 'study',
    emoji: '📖',
    vi: 'Quyển sách',
    terms: {
      'en': Term('book', '/bʊk/'),
      'ja': Term('本', 'hon'),
      'ko': Term('책', 'chaek'),
      'zh': Term('书', 'shū'),
      'fr': Term('le livre'),
      'de': Term('das Buch'),
      'es': Term('el libro'),
    },
    example: 'I am reading a good book.',
  ),
];

Word wordById(String id) => mockWords.firstWhere((w) => w.id == id);

/// Từ điển nhỏ dựng từ [mockWords].
Dictionary mockDictionary() => Dictionary(
  {for (final w in mockWords) w.id: w},
  topics: const {'kitchen': 'Nhà bếp', 'food': 'Đồ ăn', 'electronics': 'Đồ điện tử', 'furniture': 'Nội thất', 'study': 'Phòng học', 'other': 'Khác'},
);
