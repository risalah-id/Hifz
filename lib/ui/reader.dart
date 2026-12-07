import 'package:flutter/material.dart';
import '../core/quran.dart';
import '../state.dart';
import 'simak_screen.dart';
import 'theme.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key});
  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context);
    final q = app.quran;
    final qs = query.trim().toLowerCase();
    final list = q.surahs.where((s) {
      if (qs.isEmpty) return true;
      return s.latin.toLowerCase().contains(qs) ||
          s.meaning.toLowerCase().contains(qs) ||
          s.arabic.contains(qs) ||
          '${s.number}' == qs;
    }).toList();

    return DefaultTabController(
      length: 2,
      child: Constrained(
        child: Column(children: [
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 4),
            child: Text("Al-Qur'an", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: C.emeraldDark)),
          ),
          const TabBar(
            labelColor: C.emeraldDark,
            indicatorColor: C.gold,
            tabs: [Tab(text: 'Surah (114)'), Tab(text: 'Juz (30)')],
          ),
          Expanded(
            child: TabBarView(children: [
              Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: TextField(
                    onChanged: (v) => setState(() => query = v),
                    decoration: InputDecoration(
                      hintText: 'Cari surah (nama / arti / nomor)',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: C.creamDeep)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: C.creamDeep)),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: list.length,
                    itemBuilder: (c, i) {
                      final s = list[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => ReadingScreen(title: s.latin, sections: [[s.number, 1, s.count]]))),
                          child: Row(children: [
                            _badge(s.number),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(s.latin, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.emeraldDark)),
                                Text('${s.meaning} · ${s.count} ayat · ${s.meccan ? 'Makkiyah' : 'Madaniyah'}',
                                    style: const TextStyle(color: C.muted, fontSize: 12.5)),
                              ]),
                            ),
                            ArabicText(s.arabic, size: 24, height: 1.5, color: C.emeraldDark),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
              ]),
              ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                itemCount: 30,
                itemBuilder: (c, i) {
                  final j = i + 1;
                  final st = kJuzStart[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => ReadingScreen(title: 'Juz $j', sections: q.juzSections(j)))),
                      child: Row(children: [
                        _badge(j),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Juz $j', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.emeraldDark)),
                            Text('Mulai dari ${q.surah(st[0]).latin} : ${st[1]}', style: const TextStyle(color: C.muted, fontSize: 12.5)),
                          ]),
                        ),
                        const Icon(Icons.chevron_right, color: C.emeraldDark),
                      ]),
                    ),
                  );
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _badge(int n) => Container(
        width: 44, height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: C.goldSoft,
          border: Border.all(color: C.gold, width: 1.5),
        ),
        child: Text('$n', style: const TextStyle(fontWeight: FontWeight.w800, color: C.emeraldDark)),
      );
}

/// Layar baca. sections: daftar [surah, ayatAwal, ayatAkhir].
class ReadingScreen extends StatelessWidget {
  final String title;
  final List<List<int>> sections;
  const ReadingScreen({super.key, required this.title, required this.sections});

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context);
    final q = app.quran;
    final children = <Widget>[];

    for (final sec in sections) {
      final s = q.surah(sec[0]);
      final from = sec[1];
      final to = sec[2];
      children.add(_SurahHeader(surah: s, continued: from > 1));
      if (from == 1 && s.number != 1 && s.number != 9) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ArabicText(q.bismillah, size: app.arabicSize, color: C.emeraldDark),
        ));
      }
      if (app.mushafMode) {
        final spans = <InlineSpan>[];
        for (var a = from; a <= to; a++) {
          spans.add(TextSpan(text: '${s.verses[a - 1]} '));
          spans.add(TextSpan(
            text: '\uFD3F${toArabicDigits(a)}\uFD3E ',
            style: const TextStyle(color: C.gold, fontWeight: FontWeight.bold),
          ));
        }
        children.add(Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: C.gold.withAlpha(120), width: 1.5),
          ),
          child: SizedBox(
            width: double.infinity,
            child: Text.rich(
              TextSpan(children: spans, style: arabicStyle(app.arabicSize, height: 2.2)),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.justify,
            ),
          ),
        ));
      } else {
        for (var a = from; a <= to; a++) {
          final marked = app.lastReadS == s.number && app.lastReadA == a;
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              border: marked ? C.gold : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(20)),
                    child: Text('${s.number}:$a', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: C.emeraldDark)),
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Simak bacaanku',
                    icon: const Icon(Icons.mic_none_rounded, color: C.emerald),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => SimakScreen(surah: s.number, ayah: a))),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Tandai terakhir dibaca',
                    icon: Icon(marked ? Icons.bookmark : Icons.bookmark_border, color: C.gold),
                    onPressed: () => app.setLastRead(s.number, a),
                  ),
                ]),
                ArabicText('${s.verses[a - 1]} \uFD3F${toArabicDigits(a)}\uFD3E', size: app.arabicSize, align: TextAlign.right),
                if (app.showTranslation) ...[
                  const SizedBox(height: 6),
                  Text(s.translations[a - 1], style: const TextStyle(color: C.muted, fontSize: 14, height: 1.5)),
                ],
              ]),
            ),
          ));
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: app.mushafMode ? 'Tampilan per ayat' : 'Tampilan mushaf',
            icon: Icon(app.mushafMode ? Icons.view_agenda_outlined : Icons.menu_book_outlined),
            onPressed: () => app.update(() => app.mushafMode = !app.mushafMode),
          ),
          IconButton(
            tooltip: 'Ukuran huruf',
            icon: const Icon(Icons.text_fields),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (_) => const _FontSheet(),
            ),
          ),
        ],
      ),
      body: Constrained(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: children),
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  final Surah surah;
  final bool continued;
  const _SurahHeader({required this.surah, required this.continued});
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [C.emeraldDark, C.emerald]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.gold, width: 1.5),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(surah.latin, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
            Text(continued ? 'Lanjutan · ${surah.meaning}' : '${surah.meaning} · ${surah.count} ayat · ${surah.meccan ? 'Makkiyah' : 'Madaniyah'}',
                style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          ]),
        ),
        ArabicText('سورة ${surah.arabic}', size: 24, height: 1.5, color: C.goldSoft),
      ]),
    );
  }
}

class _FontSheet extends StatelessWidget {
  const _FontSheet();
  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Ukuran huruf Al-Qur\'an', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ArabicText('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ', size: app.arabicSize),
        Slider(
          min: 22, max: 48, divisions: 13,
          value: app.arabicSize,
          onChanged: (v) => app.update(() => app.arabicSize = v),
        ),
        SwitchListTile(
          title: const Text('Tampilkan terjemahan'),
          value: app.showTranslation,
          onChanged: (v) => app.update(() => app.showTranslation = v),
        ),
      ]),
    );
  }
}
