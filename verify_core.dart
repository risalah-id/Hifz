import 'dart:io';
import 'dart:math';
import '../lib/core/quran.dart';
import '../lib/core/questions.dart';
import '../lib/core/srs.dart';

void check(bool c, String m) {
  if (!c) {
    stderr.writeln('GAGAL: $m');
    exit(1);
  }
  print('ok  $m');
}

void main() {
  final q = Quran.fromJson(File('assets/data/quran.json').readAsStringSync());
  check(q.surahs.length == 114, '114 surah');
  check(q.total == 6236, '6236 ayat');
  check(q.surah(2).count == 286 && q.surah(114).count == 6 && q.surah(108).count == 3, 'jumlah ayat 2/108/114');
  check(q.globalNumber(const AyahRef(1, 1)) == 1 && q.globalNumber(const AyahRef(114, 6)) == 6236, 'nomor global');
  check(q.globalNumber(const AyahRef(2, 1)) == 8, 'Al-Baqarah:1 = 8');
  var sum = 0;
  for (var j = 1; j <= 30; j++) {
    final a = q.juzAyahs(j);
    check(a.isNotEmpty, 'juz $j tidak kosong');
    sum += a.length;
  }
  check(sum == 6236, 'jumlah ayat 30 juz = 6236 (didapat $sum)');
  check(q.juzOf(const AyahRef(2, 141)) == 1 && q.juzOf(const AyahRef(2, 142)) == 2, 'batas juz 1/2');
  check(q.juzOf(const AyahRef(114, 6)) == 30 && q.juzOf(const AyahRef(78, 1)) == 30, 'juz 30');
  check(q.juzAyahs(30).length == 564, 'juz 30 = 564 ayat');
  check(toArabicDigits(286) == '٢٨٦', 'angka Arab');
  final f = QuestionFactory(q, Random(1));
  final pool = q.allAyahs();
  for (final d in Difficulty.values) {
    for (var i = 0; i < 300; i++) {
      final a = f.tebakAyat(pool, d)!;
      if (a.options.length != (d.index + 3) || a.options[a.correctIndex] != a.answer ||
          q.text(a.options[0]) == q.text(a.options[1])) {
        check(false, 'tebakAyat $d');
      }
      final b = f.tebakAudio(pool, d)!;
      if (b.options[b.correctIndex] != b.ref) check(false, 'tebakAudio $d');
      final c = f.susunAyat(pool, d)!;
      if (c.shuffled.length != c.target.length) check(false, 'susun $d');
      final e = f.lengkapiAyat(pool, d)!;
      for (final bi in e.blanks) {
        if (!e.bank.contains(e.words[bi])) check(false, 'bank lengkapi $d');
      }
    }
    check(true, 'generator soal 4 game ($d) 300x');
  }
  final small = q.surahAyahs(112); // Al-Ikhlas, pool kecil
  check(f.tebakAyat(small, Difficulty.sulit) != null, 'pool kecil tebakAyat sulit');
  check(f.tebakAyat([const AyahRef(1, 1)], Difficulty.mudah) == null, 'ayat 1 tidak bisa jadi jawaban tebakAyat');
  final tq = f.tebakAyat([const AyahRef(2, 5)], Difficulty.sedang)!;
  check(tq.ref == const AyahRef(2, 4) && tq.answer == const AyahRef(2, 5), 'prompt = ayat sebelum jawaban');
  final st = AyahStat();
  st.answer(true, 10);
  st.answer(true, 10);
  check(st.box == 2 && st.due == 12, 'SRS naik kotak');
  st.answer(false, 12);
  check(st.box == 0 && st.due == 12, 'SRS salah -> kotak 0, due hari ini');
}
