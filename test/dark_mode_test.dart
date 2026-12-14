import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/app.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';

import 'support/helpers.dart';
import 'support/memory_repository.dart';

/// Màu tối cố định (Brand.ink, Colors.black54/45/38/26) — ở chế độ tối sẽ chìm vào nền.
bool _darkInk(Color? c) {
  if (c == null) return false;
  if (c.toARGB32() == Brand.ink.toARGB32()) return true;
  return c.r == 0 && c.g == 0 && c.b == 0 && c.a > 0 && c.a < 1;
}

/// Liệt kê chữ / icon đang hiện mà vẫn dùng màu tối cố định.
List<String> _darkOnScreen(WidgetTester t) {
  final bad = <String>[];
  for (final e in find.byType(RichText).hitTestable().evaluate()) {
    final rt = e.widget as RichText;
    rt.text.visitChildren((span) {
      if (span is TextSpan && _darkInk(span.style?.color ?? rt.text.style?.color)) {
        bad.add('chữ "${span.toPlainText()}"');
      }
      return true;
    });
  }
  for (final e in find.byType(Icon).hitTestable().evaluate()) {
    final icon = e.widget as Icon;
    if (_darkInk(icon.color)) bad.add('icon ${icon.icon}');
  }
  return bad;
}

void main() {
  testWidgets(
    'Chế độ tối: Sổ từ, Ôn tập, Cá nhân không còn chữ/icon màu tối cố định',
    (t) async {
      final repo = MemoryRepository();
      repo.settings[SettingKeys.darkMode] = '1';
      final s = await makeState(onboarded: true, seed: true, repo: repo);
      await pumpApp(t, s);
      expect(
        Theme.of(t.element(find.byType(NavigationBar))).brightness,
        Brightness.dark,
      );

      for (final tab in ['Sổ từ', 'Ôn tập', 'Cá nhân']) {
        await t.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(tab),
          ),
        );
        await t.pumpAndSettle();
        expect(_darkOnScreen(t), isEmpty, reason: 'tab $tab');
      }
    },
  );

  testWidgets('Chế độ sáng vẫn giữ màu chữ cũ (Brand.ink)', (t) async {
    final s = await makeState(onboarded: true, seed: true);
    await pumpApp(t, s);
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Ôn tập'),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Săn đồ vật'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    final style = t.widget<Text>(find.text('Săn đồ vật')).style;
    expect(style?.color, Brand.ink);
  });
}
