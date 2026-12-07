import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/quran.dart';
import 'core/questions.dart';
import 'core/srs.dart';

class DayLog {
  int answers;
  int correct;
  int xp;
  DayLog({this.answers = 0, this.correct = 0, this.xp = 0});
  Map<String, dynamic> toJson() => {'a': answers, 'c': correct, 'x': xp};
  static DayLog fromJson(Map<String, dynamic> m) =>
      DayLog(answers: m['a'] as int, correct: m['c'] as int, xp: m['x'] as int);
}

class AppState extends ChangeNotifier {
  final Quran quran;
  final SharedPreferences prefs;
  AppState(this.quran, this.prefs);

  static const _legacyKey = 'hifz_v1';
  String? uid; // akun yang sedang masuk
  int ts = 0; // waktu simpan terakhir (ms), untuk sinkronisasi
  Timer? _pushTimer;
  String get _key => uid == null ? _legacyKey : 'hifz_v1_$uid';

  int xp = 0;
  int streak = 0;
  int lastActiveDay = -1;
  int bestStreak = 0;
  int sessions = 0;
  int dailyTarget = 10; // target ayat per hari
  int dailyDoneDay = -1; // hari tantangan harian terakhir selesai
  double arabicSize = 30;
  bool showTranslation = true;
  bool mushafMode = false;
  int lastReadS = 0;
  int lastReadA = 0;
  final Set<int> targetSurahs = {};
  final Map<String, AyahStat> stats = {};
  final Map<int, DayLog> history = {};
  final Map<String, List<int>> perGame = {}; // game -> [benar, total]
  /// Riwayat setoran hafalan: {d: hari, s: surah, f: dari, t: sampai, ok: ayat sesuai, n: ayat dinilai}
  final List<Map<String, int>> setoranLog = [];

  int get today => dayNumber(DateTime.now());

  // ---------- muat & simpan ----------
  void _clearMemory() {
    xp = 0; streak = 0; bestStreak = 0; lastActiveDay = -1; sessions = 0;
    dailyTarget = 10; dailyDoneDay = -1; arabicSize = 30; showTranslation = true;
    mushafMode = false; lastReadS = 0; lastReadA = 0; ts = 0;
    targetSurahs.clear(); stats.clear(); history.clear(); perGame.clear(); setoranLog.clear();
  }

  void load() {
    final raw = prefs.getString(_key);
    _clearMemory();
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final tsRaw = m['ts'];
      ts = tsRaw is int ? tsRaw : 0; // data lama menyimpan daftar surah di 'ts'
      xp = (m['xp'] ?? 0) as int;
      streak = (m['streak'] ?? 0) as int;
      bestStreak = (m['best'] ?? 0) as int;
      lastActiveDay = (m['last'] ?? -1) as int;
      sessions = (m['sessions'] ?? 0) as int;
      dailyTarget = (m['target'] ?? 10) as int;
      dailyDoneDay = (m['daily'] ?? -1) as int;
      arabicSize = ((m['size'] ?? 30) as num).toDouble();
      showTranslation = (m['trans'] ?? true) as bool;
      mushafMode = (m['mushaf'] ?? false) as bool;
      lastReadS = (m['lrs'] ?? 0) as int;
      lastReadA = (m['lra'] ?? 0) as int;
      final tl = m['ts_surah'] ?? (tsRaw is List ? tsRaw : <dynamic>[]);
      targetSurahs.addAll((tl as List<dynamic>).cast<int>());
      ((m['stats'] ?? <String, dynamic>{}) as Map<String, dynamic>).forEach((k, v) {
        stats[k] = AyahStat.fromJson(v as Map<String, dynamic>);
      });
      ((m['hist'] ?? <String, dynamic>{}) as Map<String, dynamic>).forEach((k, v) {
        history[int.parse(k)] = DayLog.fromJson(v as Map<String, dynamic>);
      });
      for (final e in ((m['sl'] ?? <dynamic>[]) as List<dynamic>)) {
        setoranLog.add((e as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int)));
      }
      ((m['pg'] ?? <String, dynamic>{}) as Map<String, dynamic>).forEach((k, v) {
        perGame[k] = (v as List<dynamic>).cast<int>();
      });
    } catch (_) {
      // data rusak: mulai dari awal
    }
  }

  Future<void> save() async {
    ts = DateTime.now().millisecondsSinceEpoch;
    final m = {
      'xp': xp, 'streak': streak, 'best': bestStreak, 'last': lastActiveDay,
      'sessions': sessions, 'target': dailyTarget, 'daily': dailyDoneDay,
      'size': arabicSize, 'trans': showTranslation, 'mushaf': mushafMode,
      'lrs': lastReadS, 'lra': lastReadA, 'ts': ts, 'ts_surah': targetSurahs.toList(),
      'stats': stats.map((k, v) => MapEntry(k, v.toJson())),
      'hist': history.map((k, v) => MapEntry('$k', v.toJson())),
      'pg': perGame,
      'sl': setoranLog,
    };
    final json = jsonEncode(m);
    await prefs.setString(_key, json);
    _schedulePush(json);
  }

  Future<void> resetAll() async {
    _clearMemory();
    await save();
    notifyListeners();
  }

  // ---------- akun & sinkronisasi (Firestore: users/{uid}) ----------
  void _schedulePush(String json) {
    final u = uid;
    if (u == null) return;
    _pushTimer?.cancel();
    final stamp = ts;
    _pushTimer = Timer(const Duration(seconds: 4), () => _push(u, json, stamp));
  }

  Future<void> _push(String u, String json, int stamp) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(u)
          .set({'data': json, 'ts': stamp});
    } catch (_) {
      // offline: data tetap aman di perangkat, terkirim pada simpan berikutnya
    }
  }

  /// Kirim segera (dipakai sebelum keluar akun).
  Future<void> flushRemote() async {
    final u = uid;
    if (u == null) return;
    _pushTimer?.cancel();
    final raw = prefs.getString(_key);
    if (raw != null) await _push(u, raw, ts);
  }

  /// Dipanggil setelah login: muat data lokal akun, lalu gabungkan dengan cloud.
  Future<void> attachUser(String id) async {
    uid = id;
    // Pindahkan progres lama (sebelum ada login) ke akun pertama yang masuk.
    if (prefs.getString(_key) == null && prefs.getString(_legacyKey) != null) {
      await prefs.setString(_key, prefs.getString(_legacyKey)!);
      await prefs.remove(_legacyKey);
    }
    load();
    try {
      final snap = await FirebaseFirestore.instance.collection('users').doc(id).get();
      final data = snap.data();
      final remoteJson = data?['data'] as String?;
      final remoteTs = (data?['ts'] ?? 0) as int;
      if (remoteJson != null && remoteTs > ts) {
        await prefs.setString(_key, remoteJson);
        load();
      } else if (ts > remoteTs) {
        final raw = prefs.getString(_key);
        if (raw != null) await _push(id, raw, ts);
      }
    } catch (_) {
      // tanpa internet: pakai data lokal
    }
    notifyListeners();
  }

  void detachUser() {
    _pushTimer?.cancel();
    uid = null;
    _clearMemory();
    notifyListeners();
  }

  // ---------- XP & level ----------
  static int xpAtLevel(int level) => 60 * (level - 1) * (level - 1);
  int get level => sqrt(xp / 60).floor() + 1;
  int get xpIntoLevel => xp - xpAtLevel(level);
  int get xpForNext => xpAtLevel(level + 1) - xpAtLevel(level);
  double get levelProgress => (xpIntoLevel / xpForNext).clamp(0.0, 1.0);
  String get levelTitle {
    const t = ['Pemula', 'Penghafal Muda', 'Pencinta Ayat', 'Penjaga Hafalan',
      'Murojaah Setia', 'Hafizh Sejati', 'Mutqin', 'Pewaris Cahaya'];
    return t[min(t.length - 1, (level - 1) ~/ 3)];
  }

  // ---------- streak ----------
  int get currentStreak =>
      (lastActiveDay == today || lastActiveDay == today - 1) ? streak : 0;
  bool get activeToday => lastActiveDay == today;

  void _touchStreak() {
    final t = today;
    if (lastActiveDay == t) return;
    streak = (lastActiveDay == t - 1) ? streak + 1 : 1;
    lastActiveDay = t;
    if (streak > bestStreak) bestStreak = streak;
  }

  // ---------- catat jawaban ----------
  DayLog get todayLog => history[today] ?? DayLog();
  int get todayCount => todayLog.answers;

  void recordAnswer(AyahRef target, bool ok, GameType game, int gainedXp) {
    _touchStreak();
    final st = stats.putIfAbsent(target.key, () => AyahStat());
    st.answer(ok, today);
    final log = history.putIfAbsent(today, () => DayLog());
    log.answers++;
    if (ok) log.correct++;
    log.xp += gainedXp;
    xp += gainedXp;
    final pg = perGame.putIfAbsent(game.name, () => [0, 0]);
    pg[1]++;
    if (ok) pg[0]++;
    save();
    notifyListeners();
  }

  /// Hasil Simak Bacaan (pengenalan suara) satu ayat.
  void recordRecitation(AyahRef target, bool ok) {
    _touchStreak();
    final st = stats.putIfAbsent(target.key, () => AyahStat());
    st.answer(ok, today);
    final gain = ok ? 12 : 0;
    final log = history.putIfAbsent(today, () => DayLog());
    log.answers++;
    if (ok) log.correct++;
    log.xp += gain;
    xp += gain;
    final pg = perGame.putIfAbsent('simak', () => [0, 0]);
    pg[1]++;
    if (ok) pg[0]++;
    save();
    notifyListeners();
  }

  void addBonus(int bonus) {
    if (bonus <= 0) return;
    xp += bonus;
    history.putIfAbsent(today, () => DayLog()).xp += bonus;
    save();
    notifyListeners();
  }

  void finishSession() {
    sessions++;
    save();
    notifyListeners();
  }

  // ---------- Smart Review ----------
  /// Ayat yang perlu diulang: jatuh tempo, urut dari yang paling sering salah.
  List<AyahRef> dueAyahs({int limit = 200}) {
    final t = today;
    final list = stats.entries.where((e) => e.value.due <= t && e.value.box < 6).toList()
      ..sort((a, b) {
        final c = b.value.wrong.compareTo(a.value.wrong);
        return c != 0 ? c : a.value.box.compareTo(b.value.box);
      });
    return list.take(limit).map((e) => AyahRef.parse(e.key)).toList();
  }

  int get dueCount => dueAyahs().length;
  int get masteredCount => stats.values.where((s) => s.mastered).length;
  int get seenCount => stats.length;

  double surahMastery(int s) {
    final n = quran.surah(s).count;
    var m = 0;
    for (var a = 1; a <= n; a++) {
      if (stats['$s:$a']?.mastered ?? false) m++;
    }
    return m / n;
  }

  /// Banyaknya ayat dalam surah yang pernah berhasil disetorkan.
  int surahSetoranCount(int s) {
    final n = quran.surah(s).count;
    var c = 0;
    for (var a = 1; a <= n; a++) {
      if ((stats['$s:$a']?.setor ?? 0) > 0) c++;
    }
    return c;
  }

  /// Setoran hafalan (teks disembunyikan). Tiap item: (ayat, sesuai, memakai petunjuk).
  /// Setoran sesuai tanpa petunjuk langsung menjadikan ayat "lancar" (kotak 3).
  int recordSetoran(int surah, int from, int to, List<(AyahRef, bool, bool)> items) {
    if (items.isEmpty) return 0;
    _touchStreak();
    var gainTotal = 0;
    var okCount = 0;
    final log = history.putIfAbsent(today, () => DayLog());
    final pg = perGame.putIfAbsent('setoran', () => [0, 0]);
    for (final it in items) {
      final ref = it.$1, ok = it.$2, hinted = it.$3;
      final st = stats.putIfAbsent(ref.key, () => AyahStat());
      st.answer(ok, today);
      var gain = 0;
      if (ok) {
        okCount++;
        if (!hinted) {
          if (st.box < 3) st.box = 3;
          st.due = today + kIntervals[st.box];
          st.setor++;
          gain = 15;
        } else {
          gain = 8;
        }
      }
      gainTotal += gain;
      log.answers++;
      if (ok) log.correct++;
      pg[1]++;
      if (ok) pg[0]++;
    }
    log.xp += gainTotal;
    xp += gainTotal;
    setoranLog.add({'d': today, 's': surah, 'f': from, 't': to, 'ok': okCount, 'n': items.length});
    if (setoranLog.length > 150) setoranLog.removeRange(0, setoranLog.length - 150);
    save();
    notifyListeners();
    return gainTotal;
  }

  double juzMastery(int j) {
    final l = quran.juzAyahs(j);
    var m = 0;
    for (final r in l) {
      if (stats[r.key]?.mastered ?? false) m++;
    }
    return m / l.length;
  }

  // ---------- tantangan harian ----------
  bool get dailyDone => dailyDoneDay == today;

  /// Tantangan sama untuk semua pengguna pada hari yang sama.
  ({GameType game, int juz}) get dailyChallenge {
    final r = Random(today);
    final game = GameType.values[r.nextInt(GameType.values.length)];
    final juz = r.nextBool() ? 30 : 1 + r.nextInt(30);
    return (game: game, juz: juz);
  }

  void completeDaily() {
    if (dailyDone) return;
    dailyDoneDay = today;
    addBonus(50);
  }

  // ---------- pengaturan ----------
  void setLastRead(int s, int a) {
    lastReadS = s;
    lastReadA = a;
    save();
    notifyListeners();
  }

  void update(void Function() f) {
    f();
    save();
    notifyListeners();
  }
}

/// Akses state dari mana saja: Scope.of(context).
class Scope extends InheritedNotifier<AppState> {
  const Scope({super.key, required AppState state, required super.child})
      : super(notifier: state);
  static AppState of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;
}
