import 'dart:math';
import 'quran.dart';

enum GameType { tebakAyat, susunAyat, lengkapiAyat, tebakAudio }
enum Difficulty { mudah, sedang, sulit }

extension GameTypeX on GameType {
  String get title => const {
        GameType.tebakAyat: 'Tebak Ayat',
        GameType.susunAyat: 'Susun Ayat',
        GameType.lengkapiAyat: 'Lengkapi Ayat',
        GameType.tebakAudio: 'Tebak Audio',
      }[this]!;
  String get desc => const {
        GameType.tebakAyat: 'Pilih ayat lanjutan yang benar',
        GameType.susunAyat: 'Urutkan kata hingga ayat utuh',
        GameType.lengkapiAyat: 'Isi kata yang hilang',
        GameType.tebakAudio: 'Dengarkan lalu pilih ayatnya',
      }[this]!;
}

extension DifficultyX on Difficulty {
  String get label => const {
        Difficulty.mudah: 'Mudah',
        Difficulty.sedang: 'Sedang',
        Difficulty.sulit: 'Sulit',
      }[this]!;
  int get xp => const {Difficulty.mudah: 10, Difficulty.sedang: 15, Difficulty.sulit: 20}[this]!;
  /// Batas waktu per soal (detik); 0 = tanpa batas.
  int get seconds =>
      const {Difficulty.mudah: 0, Difficulty.sedang: 30, Difficulty.sulit: 20}[this]!;
}

/// Soal pilihan ganda (Tebak Ayat, Tebak Audio).
class ChoiceQuestion {
  final GameType type;
  final AyahRef ref; // ayat yang diuji
  final AyahRef answer; // ayat jawaban benar
  final List<AyahRef> options;
  final int correctIndex;
  ChoiceQuestion(this.type, this.ref, this.answer, this.options, this.correctIndex);
}

/// Soal susun kata.
class ArrangeQuestion {
  final AyahRef ref;
  final List<String> target; // urutan benar
  final List<String> shuffled;
  final bool partial; // true bila hanya potongan awal ayat
  ArrangeQuestion(this.ref, this.target, this.shuffled, this.partial);
}

/// Soal melengkapi kata.
class BlankQuestion {
  final AyahRef ref;
  final List<String> words;
  final List<int> blanks; // indeks kata yang dikosongkan (terurut)
  final List<String> bank; // pilihan kata (teracak)
  BlankQuestion(this.ref, this.words, this.blanks, this.bank);
}

class QuestionFactory {
  final Quran q;
  final Random rnd;
  QuestionFactory(this.q, [Random? r]) : rnd = r ?? Random();

  /// Ayat yang punya ayat sebelumnya dalam surah yang sama (bisa dijadikan jawaban).
  List<AyahRef> _withPrev(List<AyahRef> pool) => pool.where((r) => r.a > 1).toList();

  AyahRef _pick(List<AyahRef> pool) => pool[rnd.nextInt(pool.length)];

  /// Pengecoh sesuai kesulitan: sulit = surah yang sama, sedang = juz yang sama,
  /// mudah = acak seluruh Al-Qur'an. Selalu dilengkapi acak jika kurang.
  List<AyahRef> _distractors(AyahRef right, int n, Difficulty d) {
    final seen = <String>{q.text(right)};
    final out = <AyahRef>[];
    void tryAdd(AyahRef r) {
      if (out.length >= n) return;
      final t = q.text(r);
      if (seen.add(t)) out.add(r);
    }

    List<AyahRef> src = [];
    if (d == Difficulty.sulit) {
      src = q.surahAyahs(right.s);
    } else if (d == Difficulty.sedang) {
      src = q.juzAyahs(q.juzOf(right));
    }
    final shuffled = [...src]..shuffle(rnd);
    for (final r in shuffled) {
      tryAdd(r);
    }
    var guard = 0;
    while (out.length < n && guard++ < 500) {
      final s = 1 + rnd.nextInt(114);
      tryAdd(AyahRef(s, 1 + rnd.nextInt(q.surah(s).count)));
    }
    return out;
  }

  int _optionCount(Difficulty d) =>
      const {Difficulty.mudah: 3, Difficulty.sedang: 4, Difficulty.sulit: 5}[d]!;

  /// Tebak Ayat: tampilkan ayat sebelumnya, pilih ayat lanjutan (jawaban diambil dari pool).
  ChoiceQuestion? tebakAyat(List<AyahRef> pool, Difficulty d) {
    final p = _withPrev(pool);
    if (p.isEmpty) return null;
    final right = _pick(p);
    final ref = AyahRef(right.s, right.a - 1);
    final opts = [right, ..._distractors(right, _optionCount(d) - 1, d)]..shuffle(rnd);
    return ChoiceQuestion(GameType.tebakAyat, ref, right, opts, opts.indexOf(right));
  }

  /// Tebak Audio: dengar satu ayat, pilih teksnya.
  ChoiceQuestion? tebakAudio(List<AyahRef> pool, Difficulty d) {
    if (pool.isEmpty) return null;
    final ref = _pick(pool);
    final opts = [ref, ..._distractors(ref, _optionCount(d) - 1, d)]..shuffle(rnd);
    return ChoiceQuestion(GameType.tebakAudio, ref, ref, opts, opts.indexOf(ref));
  }

  /// Susun Ayat: jumlah kata maksimum 4/6/8 (potongan awal ayat bila lebih panjang).
  ArrangeQuestion? susunAyat(List<AyahRef> pool, Difficulty d) {
    if (pool.isEmpty) return null;
    final maxW = const {Difficulty.mudah: 4, Difficulty.sedang: 6, Difficulty.sulit: 8}[d]!;
    final candidates = pool.where((r) => words(q.text(r)).length >= 3).toList();
    final ref = _pick(candidates.isEmpty ? pool : candidates);
    final all = words(q.text(ref));
    final partial = all.length > maxW;
    final target = partial ? all.sublist(0, maxW) : all;
    var sh = [...target];
    var tries = 0;
    do {
      sh.shuffle(rnd);
    } while (sh.length > 1 && _same(sh, target) && tries++ < 20);
    return ArrangeQuestion(ref, target, sh, partial);
  }

  bool _same(List<String> a, List<String> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Lengkapi Ayat: 1/2/3 kata dikosongkan, ditambah 3 kata pengecoh.
  BlankQuestion? lengkapiAyat(List<AyahRef> pool, Difficulty d) {
    if (pool.isEmpty) return null;
    final nBlank = const {Difficulty.mudah: 1, Difficulty.sedang: 2, Difficulty.sulit: 3}[d]!;
    final candidates = pool.where((r) => words(q.text(r)).length >= nBlank + 2).toList();
    final ref = _pick(candidates.isEmpty ? pool : candidates);
    final w = words(q.text(ref));
    final k = nBlank.clamp(1, max(1, w.length - 1));
    final idx = <int>{};
    var guard = 0;
    while (idx.length < k && guard++ < 100) {
      idx.add(rnd.nextInt(w.length));
    }
    final blanks = idx.toList()..sort();
    final bank = <String>[for (final i in blanks) w[i]];
    var g2 = 0;
    while (bank.length < blanks.length + 3 && g2++ < 300) {
      final r = AyahRef(1 + rnd.nextInt(114), 1);
      final s = q.surah(r.s);
      final ww = words(s.verses[rnd.nextInt(s.count)]);
      final cand = ww[rnd.nextInt(ww.length)];
      if (!bank.contains(cand)) bank.add(cand);
    }
    bank.shuffle(rnd);
    return BlankQuestion(ref, w, blanks, bank);
  }
}
