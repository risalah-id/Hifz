import 'package:flutter/material.dart';
import '../core/questions.dart';
import '../core/srs.dart';
import '../state.dart';
import 'theme.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context);
    final today = app.today;
    final days = [for (var i = 6; i >= 0; i--) today - i];
    final maxN = days.map((d) => app.history[d]?.answers ?? 0).fold<int>(1, (a, b) => b > a ? b : a);
    const wd = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    String dayName(int d) {
      final dt = DateTime.fromMillisecondsSinceEpoch(d * 86400000, isUtc: true);
      return wd[dt.weekday - 1];
    }

    var tot = 0, ok = 0;
    for (final v in app.history.values) {
      tot += v.answers;
      ok += v.correct;
    }
    final acc = tot == 0 ? 0 : (ok / tot * 100).round();

    return Constrained(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Center(child: Text('Statistik', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: C.emeraldDark))),
          const SizedBox(height: 14),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.1,
            children: [
              _tile(Icons.local_fire_department, '${app.currentStreak} hari', 'Streak (terbaik ${app.bestStreak})'),
              _tile(Icons.bolt, '${app.xp}', 'Total XP · Level ${app.level}'),
              _tile(Icons.verified, '${app.masteredCount}', 'Ayat lancar dari ${app.seenCount} dilatih'),
              _tile(Icons.percent, '$acc%', 'Akurasi · ${app.sessions} sesi'),
            ],
          ),
          const SectionTitle('7 hari terakhir (ayat dijawab)'),
          AppCard(
            child: SizedBox(
              height: 150,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final d in days)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text('${app.history[d]?.answers ?? 0}', style: const TextStyle(fontSize: 11, color: C.muted)),
                      const SizedBox(height: 3),
                      Container(
                        height: 4 + 90.0 * (app.history[d]?.answers ?? 0) / maxN,
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: d == today ? C.gold : C.emerald,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(dayName(d), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: C.emeraldDark)),
                    ]),
                  ),
              ]),
            ),
          ),
          const SectionTitle('Akurasi per game'),
          AppCard(
            child: Column(children: [
              for (final g in [
                for (final t in GameType.values) (t.title, t.name),
                ('Simak Bacaan', 'simak'),
                ('Setoran Hafalan', 'setoran'),
              ])
                Builder(builder: (_) {
                  final pg = app.perGame[g.$2] ?? [0, 0];
                  final v = pg[1] == 0 ? 0.0 : pg[0] / pg[1];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(flex: 4, child: Text(g.$1, style: const TextStyle(fontWeight: FontWeight.w700, color: C.emeraldDark))),
                      Expanded(
                        flex: 4,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(value: v, minHeight: 9, backgroundColor: C.emeraldSoft, valueColor: const AlwaysStoppedAnimation(C.emerald)),
                        ),
                      ),
                      SizedBox(width: 70, child: Text(pg[1] == 0 ? '-' : '${pg[0]}/${pg[1]}', textAlign: TextAlign.end, style: const TextStyle(color: C.muted, fontSize: 12.5))),
                    ]),
                  );
                }),
            ]),
          ),
          const SectionTitle('Penguasaan per juz'),
          AppCard(
            child: Column(children: [
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 6, mainAxisSpacing: 8, crossAxisSpacing: 8,
                children: [
                  for (var j = 1; j <= 30; j++)
                    Builder(builder: (_) {
                      final m = app.juzMastery(j);
                      return Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Color.lerp(C.cream, C.emerald, m.clamp(0.0, 1.0)),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: C.gold.withAlpha(120)),
                        ),
                        child: Text('$j', style: TextStyle(fontWeight: FontWeight.w800, color: m > 0.5 ? Colors.white : C.emeraldDark)),
                      );
                    }),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Semakin hijau, semakin banyak ayat yang sudah lancar.', style: TextStyle(color: C.muted, fontSize: 12.5)),
            ]),
          ),
          const SectionTitle('Kotak Smart Review'),
          AppCard(
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              for (var b = 0; b <= 6; b++)
                Column(children: [
                  Text('${app.stats.values.where((s) => s.box == b).length}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.emeraldDark)),
                  Text(b == 0 ? 'Baru' : 'K$b', style: const TextStyle(color: C.muted, fontSize: 12)),
                ]),
            ]),
          ),
          const SizedBox(height: 6),
          Text('Interval ulang: ${kIntervals.skip(1).join(', ')} hari. Ayat lancar = kotak 3 ke atas.',
              style: const TextStyle(color: C.muted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _tile(IconData i, String v, String l) => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          Icon(i, color: C.gold, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: C.emeraldDark)),
              Text(l, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 11.5)),
            ]),
          ),
        ]),
      );
}
