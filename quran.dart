import 'dart:convert';

/// Satu surah beserta ayat dan terjemahan Indonesia.
class Surah {
  final int number;
  final String arabic;
  final String latin;
  final String meaning;
  final bool meccan;
  final List<String> verses;
  final List<String> translations;
  const Surah(this.number, this.arabic, this.latin, this.meaning, this.meccan,
      this.verses, this.translations);
  int get count => verses.length;
}

/// Referensi satu ayat (surah 1..114, ayat 1..n).
class AyahRef {
  final int s;
  final int a;
  const AyahRef(this.s, this.a);
  String get key => '$s:$a';
  @override
  bool operator ==(Object o) => o is AyahRef && o.s == s && o.a == a;
  @override
  int get hashCode => s * 1000 + a;
  static AyahRef parse(String k) {
    final p = k.split(':');
    return AyahRef(int.parse(p[0]), int.parse(p[1]));
  }
}

/// Awal tiap juz (surah, ayat) - 30 juz standar mushaf Madinah.
const List<List<int>> kJuzStart = [
  [1, 1], [2, 142], [2, 253], [3, 93], [4, 24], [4, 148], [5, 82],
  [6, 111], [7, 88], [8, 41], [9, 93], [11, 6], [12, 53], [15, 1],
  [17, 1], [18, 75], [21, 1], [23, 1], [25, 21], [27, 56], [29, 46],
  [33, 31], [36, 28], [39, 32], [41, 47], [46, 1], [51, 31], [58, 1],
  [67, 1], [78, 1],
];

class Quran {
  final List<Surah> surahs;
  late final List<int> _offset; // jumlah ayat sebelum surah ke-i (0-based)
  Quran(this.surahs) {
    final o = <int>[];
    var c = 0;
    for (final s in surahs) {
      o.add(c);
      c += s.count;
    }
    _offset = o;
    total = c;
  }
  late final int total;

  static Quran fromJson(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return Quran(list.map((e) {
      final m = e as Map<String, dynamic>;
      return Surah(
        m['n'] as int,
        m['a'] as String,
        m['t'] as String,
        m['i'] as String,
        (m['m'] as int) == 1,
        (m['v'] as List<dynamic>).cast<String>(),
        (m['x'] as List<dynamic>).cast<String>(),
      );
    }).toList());
  }

  Surah surah(int n) => surahs[n - 1];
  String text(AyahRef r) => surah(r.s).verses[r.a - 1];
  String translation(AyahRef r) => surah(r.s).translations[r.a - 1];

  /// Nomor ayat global 1..6236 (dipakai untuk URL audio).
  int globalNumber(AyahRef r) => _offset[r.s - 1] + r.a;

  bool hasNext(AyahRef r) => r.a < surah(r.s).count;
  AyahRef next(AyahRef r) => AyahRef(r.s, r.a + 1);

  /// Bismillah (diambil dari Al-Fatihah:1 pada sumber yang sama).
  String get bismillah => surahs[0].verses[0];

  // ---------- Juz ----------
  int juzOf(AyahRef r) {
    var j = 1;
    for (var i = 0; i < 30; i++) {
      final st = kJuzStart[i];
      if (r.s > st[0] || (r.s == st[0] && r.a >= st[1])) j = i + 1;
    }
    return j;
  }

  /// Daftar bagian (surah, awal, akhir) untuk sebuah juz.
  List<List<int>> juzSections(int juz) {
    final st = kJuzStart[juz - 1];
    final en = juz < 30 ? kJuzStart[juz] : [115, 1];
    final out = <List<int>>[];
    for (var s = st[0]; s <= 114 && s <= en[0]; s++) {
      final from = s == st[0] ? st[1] : 1;
      var to = surah(s).count;
      if (s == en[0]) {
        to = en[1] - 1;
        if (to < from) continue;
      }
      if (from <= to) out.add([s, from, to]);
    }
    return out;
  }

  List<AyahRef> juzAyahs(int juz) {
    final out = <AyahRef>[];
    for (final sec in juzSections(juz)) {
      for (var a = sec[1]; a <= sec[2]; a++) {
        out.add(AyahRef(sec[0], a));
      }
    }
    return out;
  }

  List<AyahRef> surahAyahs(int s) =>
      [for (var a = 1; a <= surah(s).count; a++) AyahRef(s, a)];

  List<AyahRef> allAyahs() => [
        for (final s in surahs)
          for (var a = 1; a <= s.count; a++) AyahRef(s.number, a)
      ];
}

String toArabicDigits(int n) {
  const d = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) => d[int.parse(c)]).join();
}

List<String> words(String t) =>
    t.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
