import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../state.dart';
import 'play.dart';
import 'simak_screen.dart';
import 'theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan', style: TextStyle(fontWeight: FontWeight.w800))),
      body: Constrained(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (app.uid != null)
              Builder(builder: (context) {
                final u = FirebaseAuth.instance.currentUser;
                return AppCard(
                  child: Row(children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: C.goldSoft,
                      backgroundImage: (u?.photoURL != null) ? NetworkImage(u!.photoURL!) : null,
                      child: (u?.photoURL == null) ? const Icon(Icons.person, color: C.emeraldDark) : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text((u?.displayName?.isNotEmpty ?? false) ? u!.displayName! : 'Akun HIFZ',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.emeraldDark)),
                        Text(u?.email ?? '', style: const TextStyle(color: C.muted, fontSize: 13)),
                        const Text('Progres tersinkron ke akun', style: TextStyle(color: C.emerald, fontSize: 12)),
                      ]),
                    ),
                    TextButton(
                      onPressed: () async {
                        final nav = Navigator.of(context);
                        await app.flushRemote();
                        await FirebaseAuth.instance.signOut();
                        nav.popUntil((r) => r.isFirst);
                      },
                      child: const Text('Keluar'),
                    ),
                  ]),
                );
              }),
            if (app.uid != null) const SizedBox(height: 12),
            AppCard(
              child: Column(children: [
                Text('Target murojaah harian: ${app.dailyTarget} ayat', style: const TextStyle(fontWeight: FontWeight.w800, color: C.emeraldDark)),
                Slider(
                  min: 5, max: 100, divisions: 19, value: app.dailyTarget.toDouble(),
                  label: '${app.dailyTarget}',
                  onChanged: (v) => app.update(() => app.dailyTarget = v.round()),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(children: [
                const Text('Tampilan Al-Qur\'an', style: TextStyle(fontWeight: FontWeight.w800, color: C.emeraldDark)),
                ArabicText('ٱلۡحَمۡدُ لِلَّهِ رَبِّ ٱلۡعَٰلَمِينَ', size: app.arabicSize),
                Slider(min: 22, max: 48, divisions: 13, value: app.arabicSize, onChanged: (v) => app.update(() => app.arabicSize = v)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tampilkan terjemahan'),
                  value: app.showTranslation,
                  onChanged: (v) => app.update(() => app.showTranslation = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tampilan mushaf (mengalir)'),
                  value: app.mushafMode,
                  onChanged: (v) => app.update(() => app.mushafMode = v),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            AppCard(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TargetScreen())),
              child: const Row(children: [
                Icon(Icons.flag, color: C.emerald),
                SizedBox(width: 12),
                Expanded(child: Text('Target hafalan (pilih surah)', style: TextStyle(fontWeight: FontWeight.w700))),
                Icon(Icons.chevron_right),
              ]),
            ),
            const SectionTitle('Tentang & sumber data'),
            const AppCard(
              child: Text(
                "HIFZ v1.0\n\n"
                "• Teks Al-Qur'an (rasm Utsmani): paket npm quran-json (CC BY-SA 4.0), bersumber dari The Noble Qur'an Encyclopedia (quranenc.com).\n"
                "• Terjemahan Indonesia: Kementerian Agama RI (via quranenc.com).\n"
                "• Audio: Mishary Rashid Alafasy via cdn.islamic.network (butuh internet).\n"
                "• Font: Traditional Arabic (jika dipasang) dengan cadangan Amiri (SIL OFL).\n\n"
                "Aplikasi ini alat bantu murojaah, bukan pengganti mushaf cetak dan guru tahsin/tahfizh.",
                style: TextStyle(height: 1.5, color: C.muted),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: C.bad, side: const BorderSide(color: C.bad)),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Hapus semua progres'),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Hapus semua progres?'),
                    content: const Text('XP, level, streak, dan data Smart Review akan dihapus permanen.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
                    ],
                  ),
                );
                if (ok == true) await app.resetAll();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class TargetScreen extends StatelessWidget {
  const TargetScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context);
    final q = app.quran;
    final chosen = app.targetSurahs.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('Target Hafalan', style: TextStyle(fontWeight: FontWeight.w800))),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: C.emerald,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah surah'),
        onPressed: () async {
          final s = await showModalBottomSheet<int>(
            context: context,
            isScrollControlled: true,
            builder: (c) => SizedBox(
              height: MediaQuery.of(c).size.height * 0.7,
              child: ListView(children: [
                for (final s in q.surahs)
                  ListTile(
                    enabled: !app.targetSurahs.contains(s.number),
                    leading: CircleAvatar(backgroundColor: C.goldSoft, child: Text('${s.number}', style: const TextStyle(color: C.emeraldDark, fontSize: 12))),
                    title: Text(s.latin),
                    subtitle: Text('${s.count} ayat'),
                    trailing: ArabicText(s.arabic, size: 20, height: 1.4),
                    onTap: () => Navigator.pop(c, s.number),
                  ),
              ]),
            ),
          );
          if (s != null) app.update(() => app.targetSurahs.add(s));
        },
      ),
      body: Constrained(
        child: chosen.isEmpty
            ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('Belum ada target. Tambahkan surah yang ingin kamu hafalkan.', textAlign: TextAlign.center, style: TextStyle(color: C.muted))))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  for (final s in chosen)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        child: Column(children: [
                          Row(children: [
                            Expanded(child: Text('${s}. ${q.surah(s).latin}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.emeraldDark))),
                            IconButton(icon: const Icon(Icons.close, size: 20), onPressed: () => app.update(() => app.targetSurahs.remove(s))),
                          ]),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(value: app.surahMastery(s), minHeight: 10, backgroundColor: C.emeraldSoft, valueColor: const AlwaysStoppedAnimation(C.emerald)),
                          ),
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text('${(app.surahMastery(s) * 100).round()}% lancar · ${q.surah(s).count} ayat', style: const TextStyle(color: C.muted, fontSize: 12.5)),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text('Disetorkan: ${app.surahSetoranCount(s)} dari ${q.surah(s).count} ayat', style: const TextStyle(color: C.emeraldDark, fontSize: 12.5, fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(height: 8),
                          Row(children: [
                            Expanded(
                              child: FilledButton.icon(
                                icon: const Icon(Icons.mic_rounded),
                                label: const Text('Setoran'),
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => SimakScreen(surah: s, ayah: _nextUnsetor(app, s), setoran: true))),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('Latih'),
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => SetupScreen(type: null, initialSurah: s))),
                              ),
                            ),
                          ]),
                        ]),
                      ),
                    ),
                  if (app.setoranLog.isNotEmpty) ...[
                    const SectionTitle('Riwayat Setoran'),
                    AppCard(
                      child: Column(children: [
                        for (final e in app.setoranLog.reversed.take(10))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(children: [
                              SizedBox(
                                width: 52,
                                child: Text(_dayLabel(e['d']!), style: const TextStyle(color: C.muted, fontSize: 12.5)),
                              ),
                              Expanded(
                                child: Text('${q.surah(e['s']!).latin} : ${e['f']}${e['t'] != e['f'] ? '-${e['t']}' : ''}',
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: C.emeraldDark)),
                              ),
                              Pill('${e['ok']}/${e['n']} ayat',
                                  icon: e['ok'] == e['n'] ? Icons.check_circle : Icons.pending,
                                  bg: e['ok'] == e['n'] ? C.emeraldSoft : C.goldSoft),
                            ]),
                          ),
                      ]),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  /// Ayat pertama yang belum pernah disetorkan (untuk titik mulai setoran).
  static int _nextUnsetor(AppState app, int s) {
    final n = app.quran.surah(s).count;
    for (var a = 1; a <= n; a++) {
      if ((app.stats['$s:$a']?.setor ?? 0) == 0) return a;
    }
    return 1;
  }

  static String _dayLabel(int day) {
    final d = DateTime.fromMillisecondsSinceEpoch(day * 86400000, isUtc: true);
    return '${d.day}/${d.month}';
  }
}
