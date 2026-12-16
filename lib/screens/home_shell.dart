import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../state/app_state.dart';
import '../widgets/celebrate.dart';
import '../widgets/motion.dart';
import 'home_screen.dart';
import 'notebook_screen.dart';
import 'profile_screen.dart';
import 'review_screen.dart';
import 'scan_screen.dart';

/// Khung chính: thanh dưới 5 nút, nút Chụp to nằm giữa (Văn chốt 16/12/2026, tham khảo
/// PictureThis). Mở app vào Trang chủ; bấm Chụp mới mở camera toàn màn hình.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  /// Tab đang mở: 0 Trang chủ, 1 Sổ từ, 2 Ôn tập, 3 Cá nhân.
  int _tab = 0;

  /// Nút giữa thanh dưới (chỉ số trong [NavigationBar]) là nút Chụp, không phải tab.
  static const _captureSlot = 2;

  AppState? _state;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AppScope.read(context);
    if (!identical(s, _state)) {
      _state?.removeListener(_onState);
      _state = s..addListener(_onState);
    }
  }

  @override
  void dispose() {
    _state?.removeListener(_onState);
    super.dispose();
  }

  /// Xong thử thách hoặc đạt mục tiêu ôn hôm nay: bắn pháo giấy (mỗi ngày một lần).
  void _onState() {
    final msg = _state?.takeCelebration();
    if (msg == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) celebrate(context, msg);
    });
  }

  void _openScan([ScanStart start = ScanStart.camera]) {
    Navigator.of(context).push(zoomRoute((_) => ScanScreen(start: start)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SwitchIn(
        trigger: _tab,
        child: IndexedStack(
        index: _tab,
        children: [
          HomeScreen(
            onScan: _openScan,
            onReview: () => setState(() => _tab = 2),
          ),
          const NotebookScreen(),
          ReviewScreen(onHunt: _openScan),
          const ProfileScreen(),
        ],
      ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab < _captureSlot ? _tab : _tab + 1,
        onDestinationSelected: (i) {
          if (i == _captureSlot) {
            _openScan();
          } else {
            setState(() => _tab = i < _captureSlot ? i : i - 1);
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Trang chủ',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Sổ từ',
          ),
          NavigationDestination(
            key: Key('nav-capture'),
            icon: _CaptureIcon(),
            label: 'Chụp',
            tooltip: 'Chụp đồ vật',
          ),
          NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            selectedIcon: Icon(Icons.quiz_rounded),
            label: 'Ôn tập',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Cá nhân',
          ),
        ],
      ),
    );
  }
}

/// Nút Chụp tròn, to hơn các nút khác.
class _CaptureIcon extends StatelessWidget {
  const _CaptureIcon();

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: Brand.teal,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Brand.teal.withValues(alpha: 0.4),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: const Icon(Icons.photo_camera_rounded, color: Colors.white, size: 28),
      ),
    );
  }
}
