import 'package:flutter/material.dart';
import '../core/questions.dart';
import '../core/quran.dart';
import '../state.dart';
import 'game_screen.dart';
import 'simak_screen.dart';
import 'theme.dart';

class PlayScreen extends StatelessWidget {
  const PlayScreen({super.key});

  static const _icons = {
    GameType.tebakAyat: Icons.quiz_outlined,
    GameType.susunAyat: Icons.swap_horiz_rounded,
    GameType.lengkapiAyat: Icons.edit_note_rounded,
    GameType.tebakAudio: Icons.headphones_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context);
    void open(GameType? t) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SetupScreen(type: t)));
    return Constrained(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Center(child: Text('Pilih Permainan', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: C.emeraldDark))),
          const SizedBox(height: 4),
          const Center(child: Text('Murojaah jadi menyenangkan', style: TextStyle(color: C.muted))),
          const SizedBox(height: 16),
          AppCard(
            color: C.goldSoft,
            border: C.gold.withAlpha(120),
            onTap: () {
              if (app.dueCount == 0) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Belum ada ayat yang perlu diulang.')));
                return;
              }
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => GameScreen(config: GameConfig.review(app))));
            },
            child: Row(children: [
              const Icon(Icons.psychology_alt, size: 38, color: C.emeraldDark),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Smart Review', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.emeraldDark)),
                  Text('${app.dueCount} ayat perlu diulang · campuran semua game', style: const TextStyle(color: C.emeraldDark, fontSize: 13)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          AppCard(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SimakScreen(surah: 1, ayah: 1))),
            child: Row(children: [
              Container(
                width: 56, height: 56,
                decoration: BoxDecoration(color: C.emerald, borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.mic_rounded, color: C.goldSoft, size: 30),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Simak Bacaan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.emeraldDark)),
                  Text('Baca atau setor hafalan, aplikasi mendengar dan menandai kata yang salah', style: TextStyle(color: C.muted, fontSize: 13)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: C.emeraldDark),
            ]),
          ),
          const SizedBox(height: 12),
          for (final g in GameType.values) ...[
            AppCard(
              onTap: () => open(g),
              child: Row(children: [
                Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(color: C.emeraldSoft, borderRadius: BorderRadius.circular(16)),
                  child: Icon(_icons[g], color: C.emerald, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(g.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.emeraldDark)),
                    Text(g.desc, style: const TextStyle(color: C.muted, fontSize: 13)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: C.emeraldDark),
              ]),
            ),
            const SizedBox(height: 12),
          ],
          AppCard(
            onTap: () => open(null),
            child: Row(children: [
              Container(
                width: 56, height: 56,
                decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.shuffle_rounded, color: C.gold, size: 30),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Campuran', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.emeraldDark)),
                  Text('Keempat game diacak', style: TextStyle(color: C.muted, fontSize: 13)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: C.emeraldDark),
            ]),
          ),
        ],
      ),
    );
  }
}

enum ScopeKind { all, surah, juz }

class SetupScreen extends StatefulWidget {
  final GameType? type;
  final int? initialSurah; // jika diisi, materi langsung "Per Surah"
  const SetupScreen({super.key, required this.type, this.initialSurah});
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  Difficulty diff = Difficulty.mudah;
  ScopeKind kind = ScopeKind.juz;
  int surah = 1;
  int juz = 30;

  @override
  void initState() {
    super.initState();
    final s = widget.initialSurah;
    if (s != null) {
      kind = ScopeKind.surah;
      surah = s;
    }
  }

  List<AyahRef> _pool(Quran q) {
    switch (kind) {
      case ScopeKind.all:
        return q.allAyahs();
      case ScopeKind.surah:
        return q.surahAyahs(surah);
      case ScopeKind.juz:
        return q.juzAyahs(juz);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context);
    final q = app.quran;
    final title = widget.type?.title ?? 'Campuran';
    return Scaffold(
      appBar: AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
      body: Constrained(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.type != null) Text(widget.type!.desc, style: const TextStyle(color: C.muted)),
            const SectionTitle('Tingkat kesulitan'),
            SegmentedButton<Difficulty>(
              segments: [for (final d in Difficulty.values) ButtonSegment(value: d, label: Text(d.label))],
              selected: {diff},
              onSelectionChanged: (s) => setState(() => diff = s.first),
              style: SegmentedButton.styleFrom(selectedBackgroundColor: C.emeraldSoft, selectedForegroundColor: C.emeraldDark),
            ),
            const SizedBox(height: 8),
            Text(
              const {
                Difficulty.mudah: 'Tanpa batas waktu, ada terjemahan, pengecoh acak.',
                Difficulty.sedang: '30 detik per soal, pengecoh dari juz yang sama.',
                Difficulty.sulit: '20 detik per soal, tanpa terjemahan, pengecoh dari surah yang sama.',
              }[diff]!,
              style: const TextStyle(color: C.muted, fontSize: 13),
            ),
            const SectionTitle('Materi'),
            Wrap(spacing: 8, children: [
              ChoiceChip(label: const Text("Seluruh Al-Qur'an"), selected: kind == ScopeKind.all, onSelected: (_) => setState(() => kind = ScopeKind.all)),
              ChoiceChip(label: const Text('Per Surah'), selected: kind == ScopeKind.surah, onSelected: (_) => setState(() => kind = ScopeKind.surah)),
              ChoiceChip(label: const Text('Per Juz'), selected: kind == ScopeKind.juz, onSelected: (_) => setState(() => kind = ScopeKind.juz)),
            ]),
            const SizedBox(height: 12),
            if (kind == ScopeKind.surah)
              _box(DropdownButton<int>(
                isExpanded: true, underline: const SizedBox(), value: surah,
                items: [for (final s in q.surahs) DropdownMenuItem(value: s.number, child: Text('${s.number}. ${s.latin} (${s.arabic})'))],
                onChanged: (v) => setState(() => surah = v ?? 1),
              )),
            if (kind == ScopeKind.juz)
              _box(DropdownButton<int>(
                isExpanded: true, underline: const SizedBox(), value: juz,
                items: [for (var j = 1; j <= 30; j++) DropdownMenuItem(value: j, child: Text('Juz $j'))],
                onChanged: (v) => setState(() => juz = v ?? 1),
              )),
            const SizedBox(height: 28),
            FilledButton.icon(
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Mulai Bermain'),
              onPressed: () {
                final pool = _pool(q);
                Navigator.of(context).pushReplacement(MaterialPageRoute(
                  builder: (_) => GameScreen(
                    config: GameConfig(type: widget.type, difficulty: diff, pool: pool, title: title),
                  ),
                ));
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _box(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.creamDeep)),
        child: child,
      );
}
