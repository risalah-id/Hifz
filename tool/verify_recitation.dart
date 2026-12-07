import 'dart:io';
import '../lib/core/quran.dart';
import '../lib/core/recitation.dart';

void check(bool c, String m) {
  if (!c) {
    stderr.writeln('GAGAL: $m');
    exit(1);
  }
  print('ok  $m');
}

String rec(Quran q, int s, int a) =>
    words(q.text(AyahRef(s, a))).map(normalizeArabic).where((w) => w.isNotEmpty).join(' ');

void main() {
  final q = Quran.fromJson(File('assets/data/quran.json').readAsStringSync());
  // 1. Normalisasi: seluruh Al-Qur'an hanya menyisakan huruf Arab dasar
  var empty = 0, bad = 0, total = 0;
  for (final r in q.allAyahs()) {
    for (final w in words(q.text(r))) {
      total++;
      final n = normalizeArabic(w);
      if (n.isEmpty) empty++;
      for (final c in n.runes) {
        if (c < 0x0621 || c > 0x064A) bad++;
      }
    }
  }
  print('kata: $total, kata kosong setelah normalisasi: $empty');
  check(bad == 0, 'hasil normalisasi hanya huruf Arab');
  check(normalizeArabic('ٱلرَّحْمَٰنِ') == 'الرحمن', 'normalisasi ٱلرَّحْمَٰنِ');
  check(normalizeArabic('أَعُوذُ') == 'اعوذ', 'normalisasi hamza');

  // 2. Al-Fatihah:2 dibaca sempurna (ejaan imla'i tanpa harakat dari pengenal suara)
  final v = words(q.text(const AyahRef(1, 2)));
  var res = alignRecitation(v, 'الحمد لله رب العالمين');
  check(res.status.every((s) => s == WordStatus.correct), 'bacaan benar semua (العالمين vs ٱلْعَٰلَمِينَ)');
  check(res.reachedEnd && res.accuracy == 1, 'mencapai akhir, akurasi 100%');

  // 3. Baru separuh dibaca -> sisanya pending
  res = alignRecitation(v, 'الحمد لله');
  check(res.status.sublist(0, 2).every((s) => s == WordStatus.correct) &&
      res.status.sublist(2).every((s) => s == WordStatus.pending), 'separuh dibaca = sisanya pending');

  // 4. Satu kata salah
  res = alignRecitation(v, 'الحمد لله سبحان العالمين');
  check(res.status[2] == WordStatus.wrong && res.heard[2] == 'سبحان', 'kata salah ditandai wrong + terdengar');
  check(res.status[0] == WordStatus.correct && res.status[3] == WordStatus.correct, 'kata lain tetap benar');

  // 5. Satu kata terlewat
  res = alignRecitation(v, 'الحمد رب العالمين');
  check(res.status[1] == WordStatus.skipped, 'kata terlewat ditandai skipped');
  check(res.correct == 3, 'tiga kata lain benar');

  // 6. Kata berlebih
  res = alignRecitation(v, 'الحمد لله لله رب العالمين');
  check(res.extra == 1 && res.status.every((s) => s == WordStatus.correct), 'kata berlebih dihitung extra');

  // 7. Ayat tanpa bacaan
  res = alignRecitation(v, '');
  check(res.status.every((s) => s == WordStatus.pending), 'transkrip kosong = semua pending');

  // 8. Semua ayat Al-Qur'an dibaca sempurna (dari teks normalisasinya) harus 100% benar
  var fail = 0;
  for (final r in q.allAyahs()) {
    final w = words(q.text(r));
    final res2 = alignRecitation(w, rec(q, r.s, r.a));
    if (res2.accuracy < 0.999 && res2.total > 0) fail++;
  }
  check(fail == 0, 'seluruh 6.236 ayat dibaca sempurna -> 100% (gagal: $fail)');

  // 9. Kata pertama ayat dibaca salah semua -> bukan dianggap benar
  res = alignRecitation(v, 'قل هو الله احد');
  check(res.accuracy < 0.5, 'bacaan ayat lain tidak dianggap benar');

  // 10. Al-Baqarah:255 (ayat panjang) sempurna dengan satu salah di tengah
  final kursi = words(q.text(const AyahRef(2, 255)));
  final t = rec(q, 2, 255).split(' ');
  t[10] = 'كتاب';
  res = alignRecitation(kursi, t.join(' '));
  check(res.wrong == 1 && res.skipped == 0 && res.correct == res.total - 1, 'Ayat Kursi: tepat 1 kata salah terdeteksi');

  // 11. Setoran beberapa ayat berurutan (Al-Fatihah 2-4)
  final multi = [for (var a = 2; a <= 4; a++) ...words(q.text(AyahRef(1, a)))];
  final lens = [for (var a = 2; a <= 4; a++) words(q.text(AyahRef(1, a))).length];
  final full = [for (var a = 2; a <= 4; a++) rec(q, 1, a)].join(' ');
  res = alignRecitation(multi, full);
  check(res.reachedEnd && res.accuracy == 1, 'setoran 3 ayat berurutan sempurna');
  // ayat 3 dilewati seluruhnya
  final skip3 = [rec(q, 1, 2), rec(q, 1, 4)].join(' ');
  res = alignRecitation(multi, skip3);
  final s3 = res.status.sublist(lens[0], lens[0] + lens[1]);
  check(s3.every((x) => x == WordStatus.skipped) && res.reachedEnd, 'ayat yang dilewati seluruhnya ditandai terlewat');
  // baru dua ayat: ayat 4 pending
  res = alignRecitation(multi, [rec(q, 1, 2), rec(q, 1, 3)].join(' '));
  check(res.status.sublist(lens[0] + lens[1]).every((x) => x == WordStatus.pending) && !res.reachedEnd, 'ayat belum dibaca = pending');
}
