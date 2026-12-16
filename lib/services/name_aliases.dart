import '../data/dictionary.dart';
import '../data/word.dart';

/// Tên gọi khác (tiếng Anh, viết thường) → khóa trong từ điển.
///
/// Gemini chỉ được gửi danh sách đồ vật (cho câu hỏi ngắn). Khi Gemini gọi tên tự do, app dò tên
/// đó trong từ điển rồi trong bảng này: ảnh bàn tay ra "palm" vẫn thành "Hand", "smartphone"
/// thành "Mobile phone", khỏi tạo từ mới trùng nghĩa. Bảng do AI soạn (16/12/2026), chưa đủ hết.
const nameAliases = <String, String>{
  // Con người
  'palm': 'Hand', 'finger': 'Hand', 'fingers': 'Hand', 'human hand': 'Hand',
  'feet': 'Foot', 'toe': 'Foot', 'toes': 'Foot',
  'hairstyle': 'Hair', 'facial hair': 'Beard', 'mustache': 'Moustache',
  'lips': 'Mouth', 'lip': 'Mouth', 'eyelashes': 'Eyelash', 'lashes': 'Eyelash',
  'man': 'Person', 'woman': 'Person', 'boy': 'Person', 'girl': 'Person',
  'human': 'Person', 'people': 'Person', 'child': 'Person', 'kid': 'Person',
  'face': 'Person', 'portrait': 'Person', 'infant': 'Baby', 'toddler': 'Baby',
  'audience': 'Crowd', 'grandmother': 'Grandparent', 'grandfather': 'Grandparent',
  'grandma': 'Grandparent', 'grandpa': 'Grandparent', 'elderly person': 'Grandparent',
  'guitarist': 'Musician', 'pianist': 'Musician', 'vocalist': 'Singer',
  // Cảnh vật
  'cloud': 'Sky', 'clouds': 'Sky', 'sunrise': 'Sunset', 'dusk': 'Sunset',
  'seaside': 'Beach', 'shore': 'Beach', 'coast': 'Beach', 'sea': 'Beach', 'ocean': 'Beach',
  'pond': 'Lake', 'stream': 'River', 'hill': 'Mountain', 'woods': 'Forest',
  'street': 'Road', 'highway': 'Road', 'house': 'Building', 'apartment': 'Building',
  'office building': 'Building', 'rice field': 'Field', 'paddy field': 'Field',
  'meadow': 'Field', 'grassland': 'Field', 'cathedral': 'Church', 'pagoda': 'Temple',
  'shrine': 'Temple', 'mist': 'Fog', 'lightning': 'Storm', 'thunderstorm': 'Storm',
  'night sky': 'Star',
  // Hoạt động
  'runner': 'Running', 'jogging': 'Running', 'dancing': 'Dance', 'dancer': 'Dance',
  'swimmer': 'Swimming', 'swimming pool': 'Swimming', 'cyclist': 'Cycling',
  'tent': 'Camping', 'football': 'Soccer', 'soccer ball': 'Soccer',
  'surfboard': 'Surfing', 'sleeping': 'Sleep',
  // Đồ vật
  'phone': 'Mobile phone', 'smartphone': 'Mobile phone', 'cell phone': 'Mobile phone',
  'cellphone': 'Mobile phone', 'iphone': 'Mobile phone',
  'notebook computer': 'Laptop', 'desktop computer': 'Computer', 'pc': 'Computer',
  'mouse': 'Computer mouse', 'tv': 'Television', 'remote': 'Remote control',
  'mug': 'Cup', 'coffee mug': 'Cup', 'drinking glass': 'Glass',
  'water bottle': 'Bottle', 'plastic bottle': 'Bottle',
  'sneaker': 'Sneakers', 'trainers': 'Sneakers', 'running shoes': 'Sneakers',
  'shoes': 'Shoe', 'eyeglasses': 'Glasses', 'spectacles': 'Glasses',
  'plastic bag': 'Bag', 'shopping bag': 'Bag', 'purse': 'Handbag',
  'rucksack': 'Backpack', 'school bag': 'Backpack', 'ballpoint pen': 'Pen',
  'exercise book': 'Notebook', 'sofa': 'Couch', 'fridge': 'Refrigerator',
  'fan': 'Electric fan', 'lamp': 'Desk lamp', 'table lamp': 'Desk lamp',
  'bulb': 'Light bulb', 'lightbulb': 'Light bulb', 'fork': 'Cutlery',
  'silverware': 'Cutlery', 'mask': 'Face mask', 'surgical mask': 'Face mask',
  'headset': 'Headphones', 'earphones': 'Headphones', 'earbuds': 'Headphones',
  'phone charger': 'Charger', 'power adapter': 'Charger', 'batteries': 'Battery',
  'wristwatch': 'Watch', 'wall clock': 'Clock', 'alarm clock': 'Clock',
  'motorbike': 'Motorcycle', 'scooter': 'Motorcycle', 'bike': 'Bicycle',
  'kitten': 'Cat', 'puppy': 'Dog', 'houseplant': 'Plant', 'potted plant': 'Plant',
  'tree': 'Plant', 'rose': 'Flower', 'computer keyboard': 'Keyboard',
  'computer monitor': 'Monitor', 'screen': 'Monitor', 'teddy bear': 'Stuffed toy',
  'plush toy': 'Stuffed toy', 'banknote': 'Money', 'cash': 'Money', 'coin': 'Money',
  'keys': 'Key', 'pair of scissors': 'Scissors', 'cigarette lighter': 'Lighter',
};

/// Tìm từ trong từ điển theo tên tự do của Gemini: đúng tên, tên gọi khác, rồi thử bỏ "s"/"es"
/// số nhiều. Bỏ mạo từ a/an/the và dấu câu ở đầu cuối. null nếu không thấy.
Word? findByName(String name, Dictionary dict) {
  var n = name.trim().toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N} \-]', unicode: true), '');
  n = n.replaceFirst(RegExp(r'^(a|an|the) '), '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (n.isEmpty) return null;
  // "mountain landscape", "beach scene" → "mountain", "beach" (đo 16/12/2026: Gemini gọi ảnh
  // núi là "mountain landscape" rồi tạo từ mới trùng nghĩa).
  final core = n.replaceFirst(RegExp(r' (landscape|scene|scenery|view)$'), '');
  final tries = [
    for (final x in {n, core}) ...[
      x,
      if (x.endsWith('es')) x.substring(0, x.length - 2),
      if (x.endsWith('s')) x.substring(0, x.length - 1),
    ],
  ];
  for (final t in tries) {
    final w = dict.find(t) ?? _alias(t, dict);
    if (w != null) return w;
  }
  return null;
}

Word? _alias(String n, Dictionary dict) {
  final key = nameAliases[n];
  return key == null ? null : dict.find(key);
}
