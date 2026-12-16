import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../state/app_state.dart';
import 'home_shell.dart';

/// Chọn các ngôn ngữ muốn học. [firstRun] = mở từ màn giới thiệu.
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key, this.firstRun = false});

  final bool firstRun;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(firstRun ? 'Chọn ngôn ngữ' : 'Ngôn ngữ học'), automaticallyImplyLeading: !firstRun),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        Text('Bạn muốn học những ngôn ngữ nào?', style: TextStyle(fontSize: 16, color: context.ink.withValues(alpha: 0.75))),
        const SizedBox(height: 4),
        Text('Đã chọn ${state.langs.length} · chọn ít nhất 1', style: const TextStyle(color: Brand.teal, fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.55,
          children: [for (final l in languages) _LangCard(l, selected: state.langs.contains(l.code), onTap: () => state.toggleLang(l.code))],
        ),
        const SizedBox(height: 20),
        Card(
          child: ListTile(
            leading: const CircleAvatar(backgroundColor: Color(0x1A12B886), child: Text('VI', style: TextStyle(fontWeight: FontWeight.w800, color: Brand.teal))),
            title: const Text('Ngôn ngữ mẹ đẻ'),
            subtitle: const Text('Tiếng Việt'),
            trailing: const Icon(Icons.lock_outline_rounded, size: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: FilledButton(
            key: const Key('lang-continue'),
            onPressed: () {
              if (firstRun) {
                state.finishOnboarding();
                Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const HomeShell()), (_) => false);
              } else {
                Navigator.of(context).pop();
              }
            },
            child: Text(firstRun ? 'Tiếp tục' : 'Xong'),
          ),
        ),
      ),
    );
  }
}

class _LangCard extends StatelessWidget {
  const _LangCard(this.lang, {required this.selected, required this.onTap});

  final Language lang;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? lang.color.withValues(alpha: 0.10) : context.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: selected ? lang.color : context.cardBorder, width: selected ? 2 : 1),
      ),
      child: InkWell(
        key: Key('lang-${lang.code}'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(radius: 16, backgroundColor: lang.color, child: Text(lang.short, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))),
              const Spacer(),
              Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined, color: selected ? lang.color : const Color(0xFFC5CDD8)),
            ]),
            const Spacer(),
            Text(lang.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: context.ink)),
          ]),
        ),
      ),
    );
  }
}
