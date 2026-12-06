import 'dart:convert';
import 'dart:math';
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

  static const _key = 'hifz_v1';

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

  int get today => dayNumber(DateTime.now());

  // ---------- muat & simpan ----------
  void load() {
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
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
      targetSurahs.addAll(((m['ts'] ?? <dynamic>[]) as List<dynamic>).cast<int>());
      ((m['stats'] ?? <String, dynamic>{}) as Map<String, dynamic>).forEach((k, v) {
        stats[k] = AyahStat.fromJson(v as Map<String, dynamic>);
      });
      ((m['hist'] ?? <String, dynamic>{}) as Map<String, dynamic>).forEach((k, v) {
        history[int.parse(k)] = DayLog.fromJson(v as Map<String, dynamic>);
      });
      ((m['pg'] ?? <String, dynamic>{}) as Map<String, dynamic>).forEach((k, v) {
        perGame[k] = (v as List<dynamic>).cast<int>();
      });
    } catch (_) {
      // data rusak: mulai dari awal
    }
  }

  Future<void> save() async {
    final m = {
      'xp': xp, 'streak': streak, 'best': bestStreak, 'last': lastActiveDay,
      'sessions': sessions, 'target': dailyTarget, 'daily': dailyDoneDay,
      'size': arabicSize, 'trans': showTranslation, 'mushaf': mushafMode,
      'lrs': lastReadS, 'lra': lastReadA, 'ts': targetSurahs.toList(),
      'stats': stats.map((k, v) => MapEntry(k, v.toJson())),
      'hist': history.map((k, v) => MapEntry('$k', v.toJson())),
      'pg': perGame,
    };
    await prefs.setString(_key, jsonEncode(m));
  }

  Future<void> resetAll() async {
    xp = 0; streak = 0; bestStreak = 0; lastActiveDay = -1; sessions = 0;
    dailyDoneDay = -1; lastReadS = 0; lastReadA = 0;
    targetSurahs.clear(); stats.clear(); history.clear(); perGame.clear();
    await save();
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
