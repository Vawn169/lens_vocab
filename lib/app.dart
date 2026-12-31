import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/vision.dart';
import 'state/app_state.dart';
import 'state/session.dart';
import 'widgets/achievements.dart';
import 'widgets/motion.dart';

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

/// Màu chữ / nền thẻ theo chế độ sáng hoặc tối. Chế độ sáng giữ đúng màu cũ
/// (Brand.ink, black54…); chế độ tối đổi sang màu sáng để không chìm vào nền.
/// Chữ nằm trên nền trắng cố định (thẻ trên camera) thì vẫn dùng Brand.ink.
extension ThemeInk on BuildContext {
  bool get _dark => Theme.of(this).brightness == Brightness.dark;

  /// Chữ chính (thay Brand.ink).
  Color get ink => _dark ? Colors.white : Brand.ink;

  /// Chữ phụ (thay Colors.black54).
  Color get muted => _dark ? Colors.white70 : Colors.black54;

  /// Chữ mờ hơn (thay Colors.black45).
  Color get faint => _dark ? Colors.white60 : Colors.black45;

  /// Icon phụ (thay Colors.black38).
  Color get faintIcon => _dark ? Colors.white54 : Colors.black38;

  /// Icon / chữ rất mờ (thay Colors.black26).
  Color get ghost => _dark ? Colors.white38 : Colors.black26;

  /// Nền thẻ (thay Colors.white cố định), cùng màu với Card.
  Color get cardBg => _dark ? const Color(0xFF1A232D) : Colors.white;

  /// Viền thẻ (thay 0xFFE3E8EF cố định).
  Color get cardBorder =>
      _dark ? const Color(0xFF2C3A48) : const Color(0xFFE3E8EF);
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
    // Mở màn mới: trượt từ phải sang và hiện dần (dễ thấy hơn kiểu mặc định).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: SlideFadePageTransitionsBuilder(),
        TargetPlatform.iOS: SlideFadePageTransitionsBuilder(),
      },
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: light ? Colors.white : const Color(0xFF1A232D),
      indicatorColor: Brand.teal.withValues(alpha: 0.18),
    ),
  );
}

/// App kèm tài khoản: đổi tài khoản thì dựng lại [LensVocabApp] từ màn đầu với sổ mới.
class SessionApp extends StatelessWidget {
  const SessionApp({super.key, required this.session, required this.services});

  final Session session;
  final Services services;

  @override
  Widget build(BuildContext context) => SessionScope(
    session: session,
    child: ListenableBuilder(
      listenable: session,
      builder: (context, _) => LensVocabApp(
        key: ValueKey('session-${session.epoch}'),
        state: session.state,
        services: services,
      ),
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
    // Văn yêu cầu 31/12/2026: phải đăng nhập mới dùng được app. Bản build không có cấu hình
    // Firebase (auth = null) thì không có gì để đăng nhập nên vào thẳng.
    final session = SessionScope.maybeOf(context);
    final locked = session?.auth != null && session?.account == null;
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
            home: locked
                ? LoginScreen(session: session!)
                : _state.onboarded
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
