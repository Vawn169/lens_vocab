import 'package:material_ui/material_ui.dart';

import 'notebook_screen.dart';
import 'profile_screen.dart';
import 'review_screen.dart';
import 'scan_screen.dart';

/// Khung chính với thanh điều hướng dưới 4 tab.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Camera chỉ chạy khi đang ở tab Quét.
      body: IndexedStack(
        index: _tab,
        children: [
          TickerMode(
            enabled: _tab == 0,
            child: ScanScreen(active: _tab == 0),
          ),
          const NotebookScreen(),
          ReviewScreen(onHunt: () => setState(() => _tab = 0)),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.center_focus_weak_rounded),
            selectedIcon: Icon(Icons.center_focus_strong_rounded),
            label: 'Quét',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Sổ từ',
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
