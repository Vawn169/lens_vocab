import 'dart:math' as math;

import '../data/repository.dart';

/// Ghép nhãn của mô hình EfficientNet-Lite4 (1000 nhãn ImageNet, xem
/// test/fixtures/imagenet_labels.txt) sang khóa trong từ điển.
///
/// ML Kit gốc (432 nhãn) không có bút, chai nước, laptop, bàn phím, chuột, chuối, cam…
/// nên app chạy thêm Lite4 (Văn duyệt 15/12/2026). Chỉ nhãn có trong bảng này mới được
/// dùng; các nhãn ImageNet khác (ví dụ 120 giống chó) bỏ qua vì ML Kit gốc đã nhận được.
/// Nhiều nhãn ImageNet cùng một từ thì cộng điểm lại (ví dụ "ballpoint" + "fountain pen").
const imagenetToDictionary = <String, String>{
  // Đồ dùng học tập / văn phòng
  'ballpoint': 'Pen',
  'fountain pen': 'Pen',
  'pencil box': 'Pencil case',
  'pencil sharpener': 'Pencil sharpener',
  'rubber eraser': 'Eraser',
  'rule': 'Ruler',
  'book jacket': 'Book',
  'comic book': 'Comics',
  'envelope': 'Envelope',
  'backpack': 'Backpack',
  'wallet': 'Wallet',
  'purse': 'Handbag',
  'plastic bag': 'Bag',
  // Đồ điện tử
  'laptop': 'Laptop',
  'notebook': 'Laptop',
  'computer keyboard': 'Keyboard',
  'typewriter keyboard': 'Keyboard',
  'mouse': 'Computer mouse',
  'monitor': 'Monitor',
  'screen': 'Monitor',
  'desktop computer': 'Computer',
  'cellular telephone': 'Mobile phone',
  'hand-held computer': 'Mobile phone',
  'television': 'Television',
  'remote control': 'Remote control',
  'digital watch': 'Watch',
  'electric fan': 'Electric fan',
  'table lamp': 'Desk lamp',
  'lampshade': 'Lampshade',
  'loudspeaker': 'Loudspeaker',
  'iPod': 'Mobile phone',
  'joystick': 'Toy',
  // Nhà bếp
  'water bottle': 'Bottle',
  'pop bottle': 'Bottle',
  'beer bottle': 'Bottle',
  'wine bottle': 'Wine',
  'water jug': 'Bottle',
  'coffee mug': 'Cup',
  'cup': 'Cup',
  'teapot': 'Teapot',
  'coffeepot': 'Teapot',
  'plate': 'Plate',
  'soup bowl': 'Bowl',
  'mixing bowl': 'Bowl',
  'wooden spoon': 'Spoon',
  'ladle': 'Spoon',
  'spatula': 'Cutlery',
  'frying pan': 'Frying pan',
  'wok': 'Frying pan',
  'refrigerator': 'Refrigerator',
  'microwave': 'Microwave',
  'toaster': 'Toaster',
  // Đồ ăn
  'banana': 'Banana',
  'orange': 'Orange',
  'lemon': 'Lemon',
  'pineapple': 'Pineapple',
  'strawberry': 'Strawberry',
  'Granny Smith': 'Apple',
  'broccoli': 'Broccoli',
  'pizza': 'Pizza',
  'cheeseburger': 'Cheeseburger',
  'hotdog': 'Hot dog',
  'ice cream': 'Gelato',
  'espresso': 'Coffee',
  // Nội thất
  'folding chair': 'Chair',
  'rocking chair': 'Chair',
  'barber chair': 'Chair',
  'studio couch': 'Couch',
  'desk': 'Desk',
  'bookcase': 'Shelf',
  'pillow': 'Pillow',
  'quilt': 'Blanket',
  'wall clock': 'Clock',
  'analog clock': 'Clock',
  'digital clock': 'Clock',
  'shower curtain': 'Curtain',
  'washbasin': 'Sink',
  // Quần áo & phụ kiện
  'sunglasses': 'Sunglasses',
  'sunglass': 'Sunglasses',
  'running shoe': 'Sneakers',
  'sandal': 'Sandal',
  'umbrella': 'Umbrella',
  'Windsor tie': 'Tie',
  // Đợt 4 (16/12/2026): đồ dùng hằng ngày.
  'lighter': 'Lighter',
  'padlock': 'Padlock',
  'candle': 'Candle',
  'iron': 'Iron',
  'bucket': 'Bucket',
  'broom': 'Broom',
  'bath towel': 'Towel',
  'toilet tissue': 'Toilet paper',
  'paper towel': 'Toilet paper',
  'screwdriver': 'Screwdriver',
  'hammer': 'Hammer',
  'perfume': 'Perfume',
  'lipstick': 'Lipstick',
  'sock': 'Sock',
  'printer': 'Printer',
  'binoculars': 'Binoculars',
  'microphone': 'Microphone',
  'radio': 'Radio',
  'Band Aid': 'Bandage',
  'cleaver': 'Knife',
  'jean': 'Jeans',
  'cowboy hat': 'Hat',
  'sombrero': 'Hat',
  'crash helmet': 'Helmet',
  'teddy': 'Stuffed toy',
  // Phương tiện
  'mountain bike': 'Bicycle',
  'moped': 'Motorcycle',
  'school bus': 'Bus',
};

/// Gộp nhãn ML Kit gốc ([base]) với nhãn ImageNet của Lite4 ([imagenet]).
/// Nhãn ImageNet được đổi sang khóa từ điển (cộng điểm các nhãn cùng từ, tối đa 1);
/// nhãn không có trong [imagenetToDictionary] bị bỏ. Cùng một khóa thì lấy điểm cao hơn.
/// Kết quả chưa sắp xếp (gọi topCandidates để sắp).
List<Candidate> mergeLabels(List<Candidate> base, List<Candidate> imagenet) {
  final mapped = <String, double>{};
  for (final c in imagenet) {
    final key = imagenetToDictionary[c.label];
    if (key == null) continue;
    mapped[key] = math.min(1.0, (mapped[key] ?? 0) + c.confidence);
  }
  final out = <String, Candidate>{};
  for (final c in base) {
    out[c.label.toLowerCase()] = c;
  }
  for (final e in mapped.entries) {
    final k = e.key.toLowerCase();
    final old = out[k];
    if (old == null || e.value > old.confidence) {
      out[k] = Candidate(old?.label ?? e.key, e.value);
    }
  }
  return out.values.toList();
}
