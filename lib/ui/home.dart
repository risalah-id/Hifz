import 'package:flutter/material.dart';
import '../core/questions.dart';
import '../state.dart';
import 'game_screen.dart';
import 'play.dart';
import 'reader.dart';
import 'settings.dart';
import 'theme.dart';

class HomeScreen extends StatelessWidget {
  final void Function(int) onGo;
  const HomeScreen({super.key, required this.onGo});

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context);
    final q = app.quran;
    final daily = app.dailyChallenge;
    final due = app.dueCount;
    final todayN = app.todayCount;
    final goal = app.dailyTarget;
    return Constrained(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(children: [
            const Expanded(
              child: Text('HIFZ', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: C.emeraldDark, letterSpacing: 2)),
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined, color: C.emeraldDark),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
          ]),
          // Kartu level
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [C.emeraldDark, C.emerald], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: const Color(0x33064B37), blurRadius: 18, offset: const Offset(0, 8))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const ArabicText('السَّلَامُ عَلَيْكُمْ', size: 26, color: C.goldSoft, height: 1.6),
              const SizedBox(height: 4),
              Text('Level ${app.level} · ${app.levelTitle}',
                  style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: app.levelProgress, minHeight: 10,
                  backgroundColor: Colors.white24, valueColor: const AlwaysStoppedAnimation(C.gold)),
              ),
              const SizedBox(height: 6),
              Text('${app.xpIntoLevel} / ${app.xpForNext} XP menuju level berikutnya',
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
              const SizedBox(height: 14),
              Row(children: [
                _mini(Icons.local_fire_department, '${app.currentStreak} hari', 'Streak'),
                const SizedBox(width: 10),
                _mini(Icons.bolt, '${app.xp}', 'Total XP'),
                const SizedBox(width: 10),
                _mini(Icons.verified, '${app.masteredCount}', 'Ayat lancar'),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          // Target harian
          AppCard(
            child: Row(children: [
              SizedBox(
                width: 64, height: 64,
                child: Stack(alignment: Alignment.center, children: [
                  CircularProgressIndicator(
                    value: (todayN / goal).clamp(0.0, 1.0), strokeWidth: 7,
                    backgroundColor: C.emeraldSoft, valueColor: const AlwaysStoppedAnimation(C.emerald)),
                  Text('${(todayN / goal * 100).clamp(0, 100).round()}%',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: C.emeraldDark)),
                ]),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Target murojaah hari ini', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.emeraldDark)),
                  const SizedBox(height: 4),
                  Text(todayN >= goal ? 'Target tercapai, Masya Allah! 🎉' : '$todayN dari $goal ayat dijawab',
                      style: const TextStyle(color: C.muted)),
                ]),
              ),
            ]),
          ),
          const SectionTitle('Mulai'),
          // Smart review
          AppCard(
            color: C.goldSoft,
            border: C.gold.withAlpha(120),
            onTap: () {
              if (due == 0) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Belum ada ayat yang perlu diulang. Mainkan game dulu agar Smart Review terisi.')));
                onGo(1);
              } else {
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => GameScreen(config: GameConfig.review(app))));
              }
            },
            child: Row(children: [
              const Icon(Icons.psychology_alt, size: 40, color: C.emeraldDark),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Smart Review', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.emeraldDark)),
                  Text(due == 0 ? 'Belum ada ayat yang perlu diulang' : '$due ayat menunggu diulang',
                      style: const TextStyle(color: C.emeraldDark)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: C.emeraldDark),
            ]),
          ),
          const SizedBox(height: 12),
          // Tantangan harian
          AppCard(
            onTap: app.dailyDone
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GameScreen(config: GameConfig.daily(app)))),
            child: Row(children: [
              Container(
                width: 52, height: 52,
                decoration: BoxDecoration(color: app.dailyDone ? C.emeraldSoft : C.goldSoft, shape: BoxShape.circle),
                child: Icon(app.dailyDone ? Icons.check_circle : Icons.emoji_events, color: app.dailyDone ? C.emerald : C.gold, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Tantangan Harian', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.emeraldDark)),
                  Text(app.dailyDone ? 'Selesai hari ini. Sampai jumpa besok!' : '${daily.game.title} · Juz ${daily.juz} · bonus +50 XP',
                      style: const TextStyle(color: C.muted)),
                ]),
              ),
              if (!app.dailyDone) const Icon(Icons.chevron_right, color: C.emeraldDark),
            ]),
          ),
          const SizedBox(height: 12),
          // Lanjut baca
          if (app.lastReadS > 0)
            AppCard(
              onTap: () {
                final s = app.lastReadS;
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ReadingScreen(
                        title: q.surah(s).latin,
                        sections: [[s, 1, q.surah(s).count]])));
              },
              child: Row(children: [
                const Icon(Icons.bookmark, size: 36, color: C.gold),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Lanjutkan membaca', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.emeraldDark)),
                    Text('${q.surah(app.lastReadS).latin} : ayat ${app.lastReadA}', style: const TextStyle(color: C.muted)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: C.emeraldDark),
              ]),
            ),
          SectionTitle('Target Hafalan', trailing: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TargetScreen())),
            child: const Text('Atur'),
          )),
          if (app.targetSurahs.isEmpty)
            AppCard(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TargetScreen())),
              child: const Row(children: [
                Icon(Icons.flag_outlined, color: C.emerald),
                SizedBox(width: 12),
                Expanded(child: Text('Pilih surah yang ingin kamu hafalkan, lalu pantau kemajuannya di sini.', style: TextStyle(color: C.muted))),
              ]),
            )
          else
            AppCard(
              child: Column(children: [
                for (final s in (app.targetSurahs.toList()..sort()).take(4))
                  InkWell(
                   onTap: () => Navigator.of(context).push(MaterialPageRoute(
                       builder: (_) => SetupScreen(type: null, initialSurah: s))),
                   child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(flex: 3, child: Text(q.surah(s).latin, style: const TextStyle(fontWeight: FontWeight.w700, color: C.emeraldDark))),
                      Expanded(
                        flex: 4,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                              value: app.surahMastery(s), minHeight: 9,
                              backgroundColor: C.emeraldSoft, valueColor: const AlwaysStoppedAnimation(C.emerald)),
                        ),
                      ),
                      SizedBox(width: 44, child: Text('${(app.surahMastery(s) * 100).round()}%', textAlign: TextAlign.end, style: const TextStyle(color: C.muted, fontSize: 12.5))),
                    ]),
                  )),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _mini(IconData i, String v, String l) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: Colors.white.withAlpha(30), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Icon(i, color: C.gold, size: 22),
            const SizedBox(height: 2),
            Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            Text(l, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
          ]),
        ),
      );
}
