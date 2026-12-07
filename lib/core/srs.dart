/// Smart Review: sistem kotak Leitner sederhana per ayat.
const List<int> kIntervals = [0, 1, 2, 4, 8, 16, 32]; // hari per kotak

int dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

class AyahStat {
  int box; // 0..6
  int due; // nomor hari jatuh tempo
  int right;
  int wrong;
  int lastDay;
  int setor; // berapa kali setoran hafalan berhasil
  AyahStat({this.box = 0, this.due = 0, this.right = 0, this.wrong = 0, this.lastDay = 0, this.setor = 0});

  bool get mastered => box >= 3;

  void answer(bool ok, int today) {
    lastDay = today;
    if (ok) {
      right++;
      if (box < 6) box++;
    } else {
      wrong++;
      box = box >= 2 ? box - 2 : 0;
    }
    due = today + kIntervals[box];
    if (!ok) due = today; // salah -> langsung masuk review
  }

  Map<String, dynamic> toJson() =>
      {'b': box, 'd': due, 'r': right, 'w': wrong, 'l': lastDay, 's': setor};
  static AyahStat fromJson(Map<String, dynamic> m) => AyahStat(
      box: m['b'] as int,
      due: m['d'] as int,
      right: m['r'] as int,
      wrong: m['w'] as int,
      lastDay: (m['l'] ?? 0) as int,
      setor: (m['s'] ?? 0) as int);
}
