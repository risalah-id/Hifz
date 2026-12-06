import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../core/questions.dart';
import '../core/quran.dart';
import '../state.dart';
import 'theme.dart';

/// Konfigurasi satu sesi permainan.
class GameConfig {
  final GameType? type; // null = campuran
  final Difficulty difficulty;
  final List<AyahRef> pool;
  final String title;
  final int rounds;
  final bool isDaily;
  final bool isReview;
  const GameConfig({
    required this.type,
    required this.difficulty,
    required this.pool,
    required this.title,
    this.rounds = 8,
    this.isDaily = false,
    this.isReview = false,
  });

  factory GameConfig.review(AppState app) => GameConfig(
        type: null,
        difficulty: Difficulty.sedang,
        pool: app.dueAyahs(limit: 60),
        title: 'Smart Review',
        rounds: min(10, max(3, app.dueCount)),
        isReview: true,
      );

  factory GameConfig.daily(AppState app) {
    final d = app.dailyChallenge;
    return GameConfig(
      type: d.game,
      difficulty: Difficulty.sedang,
      pool: app.quran.juzAyahs(d.juz),
      title: 'Tantangan Harian · Juz ${d.juz}',
      rounds: 5,
      isDaily: true,
    );
  }
}

class GameScreen extends StatefulWidget {
  final GameConfig config;
  const GameScreen({super.key, required this.config});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late AppState app;
  bool _ready = false;
  late QuestionFactory _factory;
  final _rnd = Random();

  int index = 0;
  int correct = 0;
  int combo = 0;
  int sessionXp = 0;
  int remaining = 0;
  bool? result; // null = belum dijawab
  int lastGain = 0;
  GameType game = GameType.tebakAyat;
  Object? q;
  final Set<String> _used = {};
  Timer? _timer;
  late int _levelBefore;

  GameConfig get cfg => widget.config;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    app = Scope.of(context);
    _factory = QuestionFactory(app.quran, _rnd);
    _levelBefore = app.level;
    _newQuestion();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  AyahRef _targetOf(Object o) {
    if (o is ChoiceQuestion) return o.answer;
    if (o is ArrangeQuestion) return o.ref;
    return (o as BlankQuestion).ref;
  }

  void _newQuestion() {
    final fresh = cfg.pool.where((r) => !_used.contains(r.key)).toList();
    final pool = fresh.length >= 2 ? fresh : cfg.pool;
    final order = cfg.type != null ? [cfg.type!] : ([...GameType.values]..shuffle(_rnd));
    final tryOrder = [...order, ...GameType.values.where((g) => !order.contains(g))];
    Object? made;
    GameType chosen = tryOrder.first;
    for (final g in tryOrder) {
      switch (g) {
        case GameType.tebakAyat:
          made = _factory.tebakAyat(pool, cfg.difficulty);
        case GameType.tebakAudio:
          made = _factory.tebakAudio(pool, cfg.difficulty);
        case GameType.susunAyat:
          made = _factory.susunAyat(pool, cfg.difficulty);
        case GameType.lengkapiAyat:
          made = _factory.lengkapiAyat(pool, cfg.difficulty);
      }
      if (made != null) {
        chosen = g;
        break;
      }
    }
    if (made == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
      return;
    }
    game = chosen;
    q = made;
    _used.add(_targetOf(made).key);
    result = null;
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    remaining = cfg.difficulty.seconds;
    if (remaining == 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (result != null) {
        t.cancel();
        return;
      }
      setState(() => remaining--);
      if (remaining <= 0) {
        t.cancel();
        _resolve(false);
      }
    });
  }

  void _resolve(bool ok) {
    if (result != null) return;
    _timer?.cancel();
    combo = ok ? combo + 1 : 0;
    final gain = ok ? cfg.difficulty.xp + min(combo - 1, 5) * 2 : 0;
    app.recordAnswer(_targetOf(q!), ok, game, gain);
    setState(() {
      result = ok;
      lastGain = gain;
      if (ok) correct++;
      sessionXp += gain;
    });
  }

  void _next() {
    if (index + 1 >= cfg.rounds) {
      _finish();
      return;
    }
    setState(() {
      index++;
      _newQuestion();
    });
  }

  void _finish() {
    final acc = correct / cfg.rounds;
    var bonus = 0;
    if (acc >= 0.7) {
      bonus += 10;
      app.addBonus(10);
    }
    var dailyBonus = false;
    if (cfg.isDaily && correct >= 3 && !app.dailyDone) {
      app.completeDaily(); // +50 XP
      dailyBonus = true;
      bonus += 50;
    }
    app.finishSession();
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => ResultScreen(
        config: cfg,
        correct: correct,
        xp: sessionXp + bonus,
        leveledUp: app.level > _levelBefore,
        newLevel: app.level,
        dailyBonus: dailyBonus,
      ),
    ));
  }

  Future<bool> _confirmExit() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Keluar dari permainan?'),
        content: const Text('Jawaban yang sudah kamu kirim tetap tersimpan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Lanjut main')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Keluar')),
        ],
      ),
    );
    return r ?? false;
  }

  @override
  Widget build(BuildContext context) {
    if (q == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final quran = app.quran;
    final locked = result != null;
    final target = _targetOf(q!);
    Widget view;
    final key = ValueKey('q$index');
    if (q is ChoiceQuestion) {
      view = ChoiceView(
        key: key, q: q as ChoiceQuestion, quran: quran, locked: locked, difficulty: cfg.difficulty,
        onPick: (i) => _resolve(i == (q as ChoiceQuestion).correctIndex),
      );
    } else if (q is ArrangeQuestion) {
      view = ArrangeView(
        key: key, q: q as ArrangeQuestion, quran: quran, locked: locked, difficulty: cfg.difficulty, onDone: _resolve);
    } else {
      view = BlankView(
        key: key, q: q as BlankQuestion, quran: quran, locked: locked, difficulty: cfg.difficulty, onDone: _resolve);
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmExit()) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(cfg.isReview ? 'Smart Review' : game.title, style: const TextStyle(fontWeight: FontWeight.w800)),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () async {
              final nav = Navigator.of(context);
              if (await _confirmExit()) nav.pop();
            },
          ),
        ),
        body: Constrained(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(children: [
                Row(children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (index + (locked ? 1 : 0)) / cfg.rounds, minHeight: 10,
                        backgroundColor: C.creamDeep, valueColor: const AlwaysStoppedAnimation(C.emerald)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('${index + 1}/${cfg.rounds}', style: const TextStyle(fontWeight: FontWeight.w800, color: C.emeraldDark)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Pill(cfg.difficulty.label, icon: Icons.speed),
                  const SizedBox(width: 6),
                  Pill('+$sessionXp XP', icon: Icons.bolt),
                  if (combo >= 2) ...[const SizedBox(width: 6), Pill('x$combo', icon: Icons.local_fire_department, bg: C.badSoft, fg: C.bad)],
                  const Spacer(),
                  if (cfg.difficulty.seconds > 0 && !locked)
                    Pill('$remaining dtk', icon: Icons.timer_outlined,
                        bg: remaining <= 5 ? C.badSoft : C.emeraldSoft, fg: remaining <= 5 ? C.bad : C.emeraldDark),
                ]),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Column(children: [
                  view,
                  if (locked) ...[
                    const SizedBox(height: 14),
                    _ResultPanel(ok: result!, gain: lastGain, ref: target, quran: quran),
                  ],
                ]),
              ),
            ),
            if (locked)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _next,
                    child: Text(index + 1 >= cfg.rounds ? 'Lihat Hasil' : 'Lanjut'),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Panel hasil: menampilkan ayat lengkap agar tetap jadi sarana murojaah.
class _ResultPanel extends StatelessWidget {
  final bool ok;
  final int gain;
  final AyahRef ref;
  final Quran quran;
  const _ResultPanel({required this.ok, required this.gain, required this.ref, required this.quran});
  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: ok ? C.emeraldSoft : C.badSoft,
      border: ok ? C.emerald.withAlpha(90) : C.bad.withAlpha(90),
      child: Column(children: [
        Row(children: [
          Icon(ok ? Icons.check_circle : Icons.cancel, color: ok ? C.emerald : C.bad, size: 28),
          const SizedBox(width: 8),
          Expanded(
            child: Text(ok ? 'Benar! +$gain XP' : 'Belum tepat, ayo ulangi lagi',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ok ? C.emeraldDark : C.bad)),
          ),
        ]),
        const SizedBox(height: 8),
        const GoldDivider(),
        ArabicText('${quran.text(ref)} \uFD3F${toArabicDigits(ref.a)}\uFD3E', size: 26),
        Text(quran.translation(ref), textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13.5)),
        const SizedBox(height: 4),
        Text('QS. ${quran.surah(ref.s).latin} : ${ref.a}',
            style: const TextStyle(fontWeight: FontWeight.w700, color: C.emeraldDark, fontSize: 13)),
      ]),
    );
  }
}

// ============================================================
// Pilihan ganda: Tebak Ayat & Tebak Audio
// ============================================================
class ChoiceView extends StatefulWidget {
  final ChoiceQuestion q;
  final Quran quran;
  final bool locked;
  final Difficulty difficulty;
  final void Function(int) onPick;
  const ChoiceView({super.key, required this.q, required this.quran, required this.locked, required this.difficulty, required this.onPick});
  @override
  State<ChoiceView> createState() => _ChoiceViewState();
}

class _ChoiceViewState extends State<ChoiceView> {
  int? picked;
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _sub;
  bool _playing = false;
  bool _loaded = false;
  String? _err;

  bool get isAudio => widget.q.type == GameType.tebakAudio;

  @override
  void initState() {
    super.initState();
    if (isAudio) {
      _player = AudioPlayer();
      _sub = _player!.playerStateStream.listen((s) {
        if (!mounted) return;
        final playing = s.playing && s.processingState != ProcessingState.completed;
        if (playing != _playing) setState(() => _playing = playing);
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  String get _url =>
      'https://cdn.islamic.network/quran/audio/128/ar.alafasy/${widget.quran.globalNumber(widget.q.ref)}.mp3';

  Future<void> _toggle() async {
    final p = _player;
    if (p == null) return;
    try {
      setState(() => _err = null);
      if (!_loaded) {
        await p.setUrl(_url);
        _loaded = true;
      }
      if (p.playing) {
        await p.pause();
        return;
      }
      if (p.processingState == ProcessingState.completed) {
        await p.seek(Duration.zero);
      }
      p.play().catchError((Object e) {
        if (mounted) setState(() => _err = 'Audio gagal diputar. Periksa koneksi internet.');
      });
    } catch (e) {
      if (mounted) setState(() => _err = 'Audio gagal dimuat. Periksa koneksi internet.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    final quran = widget.quran;
    final showHint = widget.difficulty == Difficulty.mudah;
    return Column(children: [
      if (!isAudio)
        AppCard(
          child: Column(children: [
            Pill('QS. ${quran.surah(q.ref.s).latin} : ${q.ref.a}', icon: Icons.menu_book),
            const SizedBox(height: 6),
            ArabicText(quran.text(q.ref), size: 28),
            if (showHint)
              Text(quran.translation(q.ref), textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13.5)),
            const SizedBox(height: 8),
            const GoldDivider(),
            const SizedBox(height: 8),
            const Text('Manakah ayat selanjutnya?', style: TextStyle(fontWeight: FontWeight.w800, color: C.emeraldDark, fontSize: 16)),
          ]),
        )
      else
        AppCard(
          child: Column(children: [
            const Text('Dengarkan bacaan, lalu pilih ayatnya', style: TextStyle(fontWeight: FontWeight.w800, color: C.emeraldDark, fontSize: 16)),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: _toggle,
              child: Container(
                width: 88, height: 88,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [C.emerald, C.emeraldDark]),
                  boxShadow: [BoxShadow(color: Color(0x40064B37), blurRadius: 14, offset: Offset(0, 6))],
                ),
                child: Icon(_playing ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 48),
              ),
            ),
            const SizedBox(height: 8),
            Text(_playing ? 'Memutar…' : 'Ketuk untuk memutar', style: const TextStyle(color: C.muted)),
            if (_err != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_err!, style: const TextStyle(color: C.bad))),
            const Text('Qari: Mishary Rashid Alafasy (butuh internet)', style: TextStyle(color: C.muted, fontSize: 11.5)),
          ]),
        ),
      const SizedBox(height: 12),
      for (var i = 0; i < q.options.length; i++) _option(i),
    ]);
  }

  Widget _option(int i) {
    final q = widget.q;
    final locked = widget.locked;
    Color bg = Colors.white;
    Color border = C.creamDeep;
    if (locked) {
      if (i == q.correctIndex) {
        bg = C.emeraldSoft;
        border = C.emerald;
      } else if (i == picked) {
        bg = C.badSoft;
        border = C.bad;
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: locked && i != q.correctIndex && i != picked ? 0.55 : 1,
        child: AppCard(
          color: bg,
          border: border,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          onTap: locked
              ? null
              : () {
                  setState(() => picked = i);
                  widget.onPick(i);
                },
          child: SizedBox(
            width: double.infinity,
            child: ArabicText(widget.quran.text(q.options[i]), size: 23, height: 1.9),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Susun Ayat
// ============================================================
class ArrangeView extends StatefulWidget {
  final ArrangeQuestion q;
  final Quran quran;
  final bool locked;
  final Difficulty difficulty;
  final void Function(bool) onDone;
  const ArrangeView({super.key, required this.q, required this.quran, required this.locked, required this.difficulty, required this.onDone});
  @override
  State<ArrangeView> createState() => _ArrangeViewState();
}

class _ArrangeViewState extends State<ArrangeView> {
  final List<int> chosen = [];

  void _tapBank(int i) {
    if (widget.locked || chosen.contains(i)) return;
    setState(() => chosen.add(i));
    if (chosen.length == widget.q.target.length) {
      var ok = true;
      for (var k = 0; k < chosen.length; k++) {
        if (widget.q.shuffled[chosen[k]] != widget.q.target[k]) ok = false;
      }
      widget.onDone(ok);
    }
  }

  void _tapChosen(int pos) {
    if (widget.locked) return;
    setState(() => chosen.removeAt(pos));
  }

  Widget _chip(String w, {Color bg = Colors.white, Color border = C.creamDeep, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: border, width: 1.5)),
        child: Text(w, textDirection: TextDirection.rtl, style: arabicStyle(26, height: 1.7)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    final quran = widget.quran;
    final hint = widget.difficulty != Difficulty.sulit;
    return Column(children: [
      AppCard(
        child: Column(children: [
          Pill('QS. ${quran.surah(q.ref.s).latin} : ${q.ref.a}', icon: Icons.menu_book),
          const SizedBox(height: 8),
          Text(q.partial ? 'Susun potongan awal ayat ini' : 'Susun kata menjadi ayat yang utuh',
              style: const TextStyle(fontWeight: FontWeight.w800, color: C.emeraldDark, fontSize: 16)),
          if (hint) ...[
            const SizedBox(height: 6),
            Text(quran.translation(q.ref), textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13.5)),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 110),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: C.goldSoft.withAlpha(120),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.gold.withAlpha(140), width: 1.5),
        ),
        child: chosen.isEmpty
            ? const Center(child: Padding(padding: EdgeInsets.all(18), child: Text('Ketuk kata di bawah, mulai dari kata pertama', style: TextStyle(color: C.muted))))
            : Wrap(
                textDirection: TextDirection.rtl,
                alignment: WrapAlignment.center,
                spacing: 8, runSpacing: 8,
                children: [
                  for (var p = 0; p < chosen.length; p++)
                    _chip(
                      q.shuffled[chosen[p]],
                      bg: !widget.locked ? Colors.white : (q.shuffled[chosen[p]] == q.target[p] ? C.emeraldSoft : C.badSoft),
                      border: !widget.locked ? C.gold : (q.shuffled[chosen[p]] == q.target[p] ? C.emerald : C.bad),
                      onTap: () => _tapChosen(p),
                    ),
                ],
              ),
      ),
      const SizedBox(height: 14),
      Wrap(
        textDirection: TextDirection.rtl,
        alignment: WrapAlignment.center,
        spacing: 8, runSpacing: 8,
        children: [
          for (var i = 0; i < q.shuffled.length; i++)
            Opacity(
              opacity: chosen.contains(i) ? 0.25 : 1,
              child: _chip(q.shuffled[i], onTap: () => _tapBank(i)),
            ),
        ],
      ),
      if (!widget.locked && chosen.isNotEmpty)
        TextButton.icon(
          onPressed: () => setState(chosen.clear),
          icon: const Icon(Icons.refresh),
          label: const Text('Ulangi susunan'),
        ),
    ]);
  }
}

// ============================================================
// Lengkapi Ayat
// ============================================================
class BlankView extends StatefulWidget {
  final BlankQuestion q;
  final Quran quran;
  final bool locked;
  final Difficulty difficulty;
  final void Function(bool) onDone;
  const BlankView({super.key, required this.q, required this.quran, required this.locked, required this.difficulty, required this.onDone});
  @override
  State<BlankView> createState() => _BlankViewState();
}

class _BlankViewState extends State<BlankView> {
  late final List<int?> filled = List<int?>.filled(widget.q.blanks.length, null);

  void _tapBank(int bi) {
    if (widget.locked || filled.contains(bi)) return;
    final slot = filled.indexOf(null);
    if (slot < 0) return;
    setState(() => filled[slot] = bi);
    if (!filled.contains(null)) {
      var ok = true;
      for (var j = 0; j < filled.length; j++) {
        if (widget.q.bank[filled[j]!] != widget.q.words[widget.q.blanks[j]]) ok = false;
      }
      widget.onDone(ok);
    }
  }

  void _clearSlot(int j) {
    if (widget.locked) return;
    setState(() => filled[j] = null);
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    final quran = widget.quran;
    final hint = widget.difficulty != Difficulty.sulit;
    final items = <Widget>[];
    for (var i = 0; i < q.words.length; i++) {
      final j = q.blanks.indexOf(i);
      if (j < 0) {
        items.add(Text(q.words[i], textDirection: TextDirection.rtl, style: arabicStyle(27, height: 1.9)));
      } else {
        final bi = filled[j];
        final txt = bi == null ? null : q.bank[bi];
        final correct = txt == q.words[i];
        Color bg = C.goldSoft;
        Color bd = C.gold;
        if (widget.locked) {
          bg = correct ? C.emeraldSoft : C.badSoft;
          bd = correct ? C.emerald : C.bad;
        }
        items.add(GestureDetector(
          onTap: () => _clearSlot(j),
          child: Container(
            constraints: const BoxConstraints(minWidth: 64),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: bd, width: 1.6)),
            child: Text(txt ?? (widget.locked ? q.words[i] : '＿＿＿'),
                textAlign: TextAlign.center, textDirection: TextDirection.rtl,
                style: arabicStyle(27, height: 1.7, color: txt == null && !widget.locked ? C.muted : C.ink)),
          ),
        ));
      }
    }
    return Column(children: [
      AppCard(
        child: Column(children: [
          Pill('QS. ${quran.surah(q.ref.s).latin} : ${q.ref.a}', icon: Icons.menu_book),
          const SizedBox(height: 8),
          const Text('Lengkapi kata yang hilang', style: TextStyle(fontWeight: FontWeight.w800, color: C.emeraldDark, fontSize: 16)),
          if (hint) ...[
            const SizedBox(height: 6),
            Text(quran.translation(q.ref), textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13.5)),
          ],
          const SizedBox(height: 10),
          const GoldDivider(),
          const SizedBox(height: 8),
          Wrap(
            textDirection: TextDirection.rtl,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8, runSpacing: 4,
            children: items,
          ),
        ]),
      ),
      const SizedBox(height: 14),
      Wrap(
        textDirection: TextDirection.rtl,
        alignment: WrapAlignment.center,
        spacing: 8, runSpacing: 8,
        children: [
          for (var i = 0; i < q.bank.length; i++)
            Opacity(
              opacity: filled.contains(i) ? 0.25 : 1,
              child: GestureDetector(
                onTap: () => _tapBank(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.creamDeep, width: 1.5)),
                  child: Text(q.bank[i], textDirection: TextDirection.rtl, style: arabicStyle(26, height: 1.7)),
                ),
              ),
            ),
        ],
      ),
    ]);
  }
}

// ============================================================
// Hasil sesi
// ============================================================
class ResultScreen extends StatelessWidget {
  final GameConfig config;
  final int correct;
  final int xp;
  final bool leveledUp;
  final int newLevel;
  final bool dailyBonus;
  const ResultScreen({super.key, required this.config, required this.correct, required this.xp, required this.leveledUp, required this.newLevel, required this.dailyBonus});

  @override
  Widget build(BuildContext context) {
    final acc = correct / config.rounds;
    final stars = acc >= 0.9 ? 3 : (acc >= 0.6 ? 2 : (acc > 0 ? 1 : 0));
    final msg = acc >= 0.9
        ? "Masya Allah, hafalanmu kuat!"
        : acc >= 0.6
            ? 'Bagus! Terus ulangi agar makin lancar.'
            : 'Tidak apa-apa, ayat yang salah masuk ke Smart Review.';
    return Scaffold(
      body: SafeArea(
        child: Constrained(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const ArabicText('بَارَكَ اللّٰهُ فِيكَ', size: 34, color: C.emeraldDark),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < 3; i++)
                  Icon(i < stars ? Icons.star_rounded : Icons.star_outline_rounded, size: 56, color: C.gold),
              ]),
              const SizedBox(height: 10),
              Text('$correct dari ${config.rounds} benar', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: C.emeraldDark)),
              const SizedBox(height: 6),
              Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
              const SizedBox(height: 18),
              AppCard(
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  Column(children: [const Icon(Icons.bolt, color: C.gold, size: 30), Text('+$xp XP', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))]),
                  Column(children: [const Icon(Icons.percent, color: C.emerald, size: 30), Text('${(acc * 100).round()}% akurat', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))]),
                ]),
              ),
              if (leveledUp) ...[
                const SizedBox(height: 12),
                AppCard(color: C.goldSoft, child: Row(children: [
                  const Icon(Icons.workspace_premium, color: C.gold, size: 34),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Naik ke Level $newLevel!', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.emeraldDark))),
                ])),
              ],
              if (dailyBonus) ...[
                const SizedBox(height: 12),
                AppCard(color: C.emeraldSoft, child: const Row(children: [
                  Icon(Icons.emoji_events, color: C.emerald, size: 34),
                  SizedBox(width: 12),
                  Expanded(child: Text('Tantangan harian selesai! Bonus +50 XP', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.emeraldDark))),
                ])),
              ],
              const Spacer(),
              if (!config.isDaily)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      final app = Scope.of(context);
                      final cfg = config.isReview ? GameConfig.review(app) : config;
                      if (cfg.pool.isEmpty) {
                        Navigator.of(context).popUntil((r) => r.isFirst);
                        return;
                      }
                      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => GameScreen(config: cfg)));
                    },
                    child: const Text('Main Lagi'),
                  ),
                ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                  child: const Text('Selesai'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
