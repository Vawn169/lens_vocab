import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/vision.dart';
import 'state/app_state.dart';
import 'widgets/achievements.dart';

/// Màu thương hiệu, khớp với icon.
abstract final class Brand {
  static const teal = Color(0xFF12B886);
  static const blue = Color(0xFF1C7ED6);
  static const orange = Color(0xFFFF922B);
  static const ink = Color(0xFF1B2B3A);
  static const bg = Color(0xFFF6F8FB);
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [teal, blue],
  );
}

ThemeData buildTheme(Brightness b) {
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.teal,
    brightness: b,
    primary: b == Brightness.light ? const Color(0xFF0C8F6A) : Brand.teal,
  );
  final light = b == Brightness.light;
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: light ? Brand.bg : const Color(0xFF10161D),
    appBarTheme: AppBarTheme(
      backgroundColor: light ? Brand.bg : const Color(0xFF10161D),
      foregroundColor: light ? Brand.ink : Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: light ? Brand.ink : Colors.white,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: light ? Colors.white : const Color(0xFF1A232D),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: EdgeInsets.zero,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? Colors.white : const Color(0xFF1A232D),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: light ? Colors.white : const Color(0xFF1A232D),
      indicatorColor: Brand.teal.withValues(alpha: 0.18),
    ),
  );
}

class LensVocabApp extends StatefulWidget {
  const LensVocabApp({super.key, required this.state, required this.services});

  /// Trạng thái đã nạp từ máy (xem `main.dart`); test truyền bản riêng.
  final AppState state;

  /// Camera, ML Kit, thư viện ảnh: bản thật trên máy, bản giả khi test.
  final Services services;

  @override
  State<LensVocabApp> createState() => _LensVocabAppState();
}

class _LensVocabAppState extends State<LensVocabApp> {
  AppState get _state => widget.state;

  @override
  Widget build(BuildContext context) {
    return ServicesScope(
      services: widget.services,
      child: AppScope(
        state: _state,
        child: ListenableBuilder(
          listenable: _state,
          builder: (context, _) => MaterialApp(
            title: 'LensVocab',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            themeMode: _state.darkMode ? ThemeMode.dark : ThemeMode.light,
            home: _state.onboarded
                ? const HomeShell()
                : const OnboardingScreen(),
            builder: (context, child) => AchievementWatcher(
              state: _state,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
