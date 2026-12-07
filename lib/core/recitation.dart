/// Pencocokan bacaan pengguna (hasil pengenalan suara) dengan teks ayat.
/// Murni Dart, tanpa Flutter, supaya bisa diuji.

/// Buang harakat, tanda Qur'ani, tatweel, dan samakan variasi huruf
/// (أ إ آ ٱ -> ا, ى ئ -> ي, ؤ -> و, ة -> ه). Hanya huruf Arab yang disisakan.
String normalizeArabic(String s) {
  final sb = StringBuffer();
  for (final r in s.runes) {
    if ((r >= 0x064B && r <= 0x065F) ||
        r == 0x0670 ||
        r == 0x0640 ||
        (r >= 0x06D6 && r <= 0x06ED) ||
        (r >= 0x08D3 && r <= 0x08FF)) {
      continue;
    }
    var c = r;
    switch (r) {
      case 0x0622:
      case 0x0623:
      case 0x0625:
      case 0x0671:
        c = 0x0627;
      case 0x0649:
      case 0x0626:
      case 0x06CC:
        c = 0x064A;
      case 0x0624:
        c = 0x0648;
      case 0x0629:
        c = 0x0647;
      case 0x06A9:
        c = 0x0643;
    }
    if (c >= 0x0621 && c <= 0x064A) sb.writeCharCode(c);
  }
  return sb.toString();
}

int editDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var v = prev[j - 1] + cost;
      if (prev[j] + 1 < v) v = prev[j] + 1;
      if (cur[j - 1] + 1 < v) v = cur[j - 1] + 1;
      cur[j] = v;
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Dua kata (sudah dinormalisasi) dianggap sama bila cukup mirip.
bool wordsMatch(String a, String b, double threshold) {
  if (a == b) return true;
  final m = a.length > b.length ? a.length : b.length;
  if (m <= 2) return false;
  return 1 - editDistance(a, b) / m >= threshold;
}

enum WordStatus { pending, correct, wrong, skipped, ignored }

class RecitationResult {
  final List<WordStatus> status; // per kata ayat
  final List<String?> heard; // kata yang terdengar (untuk status wrong)
  final int extra; // kata berlebih yang terdengar
  final int progress; // jumlah kata ayat yang sudah dilewati bacaan
  final int total; // jumlah kata yang dinilai (tanpa ignored)
  const RecitationResult(this.status, this.heard, this.extra, this.progress, this.total);

  int get correct => status.where((s) => s == WordStatus.correct).length;
  int get wrong => status.where((s) => s == WordStatus.wrong).length;
  int get skipped => status.where((s) => s == WordStatus.skipped).length;
  bool get reachedEnd => total > 0 && progress >= total;
  double get accuracy => total == 0 ? 0 : correct / total;
}

/// Sejajarkan kata-kata ayat dengan transkrip. Kata ayat yang belum sempat
/// dibaca ditandai pending; yang terlewat = skipped; yang beda = wrong.
RecitationResult alignRecitation(List<String> verseWords, String transcript,
    {double threshold = 0.72}) {
  final nAll = verseWords.length;
  final idx = <int>[]; // indeks kata ayat yang punya huruf
  final e = <String>[];
  for (var i = 0; i < nAll; i++) {
    final w = normalizeArabic(verseWords[i]);
    if (w.isNotEmpty) {
      idx.add(i);
      e.add(w);
    }
  }
  final r = transcript
      .split(RegExp(r'\s+'))
      .map(normalizeArabic)
      .where((w) => w.isNotEmpty)
      .toList();
  final status = List<WordStatus>.filled(nAll, WordStatus.pending);
  final heard = List<String?>.filled(nAll, null);
  for (var i = 0; i < nAll; i++) {
    if (!idx.contains(i)) status[i] = WordStatus.ignored;
  }
  final n = e.length, m = r.length;
  if (m == 0 || n == 0) return RecitationResult(status, heard, 0, 0, n);

  final d = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = 0; i <= n; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= m; j++) {
    d[0][j] = j;
  }
  bool eq(int i, int j) => wordsMatch(e[i - 1], r[j - 1], threshold);
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      var v = d[i - 1][j - 1] + (eq(i, j) ? 0 : 1);
      if (d[i - 1][j] + 1 < v) v = d[i - 1][j] + 1;
      if (d[i][j - 1] + 1 < v) v = d[i][j - 1] + 1;
      d[i][j] = v;
    }
  }
  // Akhir bacaan: kata ayat sisanya bebas (belum dibaca). Seri -> pilih i terbesar.
  var best = 0;
  for (var i = 0; i <= n; i++) {
    if (d[i][m] <= d[best][m]) best = i;
  }
  var i = best, j = m, extra = 0;
  while (i > 0 || j > 0) {
    if (i > 0 && j > 0 && d[i][j] == d[i - 1][j - 1] + (eq(i, j) ? 0 : 1)) {
      if (eq(i, j)) {
        status[idx[i - 1]] = WordStatus.correct;
      } else {
        status[idx[i - 1]] = WordStatus.wrong;
        heard[idx[i - 1]] = r[j - 1];
      }
      i--;
      j--;
    } else if (i > 0 && d[i][j] == d[i - 1][j] + 1) {
      status[idx[i - 1]] = WordStatus.skipped;
      i--;
    } else {
      extra++;
      j--;
    }
  }
  return RecitationResult(status, heard, extra, best, n);
}
