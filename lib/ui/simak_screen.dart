import 'dart:async';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../core/quran.dart';
import '../core/recitation.dart';
import '../state.dart';
import 'theme.dart';

/// Hasil penilaian satu ayat dalam rentang yang dibaca.
class _Outcome {
  final int ayah;
  final bool reached; // seluruh kata ayat sudah dilewati bacaan
  final bool ok;
  final bool hinted;
  final int correct;
  final int total;
  const _Outcome(this.ayah, this.reached, this.ok, this.hinted, this.correct, this.total);
}

/// Simak Bacaan & Setoran Hafalan.
/// - Mode Baca: teks terlihat, aplikasi menandai kata benar/salah/terlewat.
/// - Mode Setoran: teks disembunyikan (hafalan). Setoran sesuai menjadikan ayat
///   "lancar" dan mengisi Target Hafalan.
class SimakScreen extends StatefulWidget {
  final int surah;
  final int ayah;
  final bool setoran;
  const SimakScreen({super.key, required this.surah, required this.ayah, this.setoran = false});
  @override
  State<SimakScreen> createState() => _SimakScreenState();
}

class _SimakScreenState extends State<SimakScreen> {
  late AppState app;
  bool _init = false;
  late int s;
  late int from;
  late int to;
  late bool setoran;

  // data kata
  List<List<String>> _vw = [];
  List<String> _flat = [];
  List<int> _off = [];

  final _speech = stt.SpeechToText();
  bool _ready = false;
  bool _checking = true;
  String? _locale;
  bool _want = false;
  bool _listening = false;
  String _final = '';
  String _partial = '';
  String? _error;
  int _strict = 1;
  RecitationResult? _res;
  bool _finished = false;
  bool _saved = false;
  int _gain = 0;
  final Set<int> _hinted = {};
  Timer? _endTimer;

  static const _thr = [0.6, 0.72, 0.85];

  @override
  void initState() {
    super.initState();
    s = widget.surah;
    from = widget.ayah;
    to = widget.ayah;
    setoran = widget.setoran;
    if (setoran) to = from; // mulai dari satu ayat; bisa diperluas
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    app = Scope.of(context);
    final n = app.quran.surah(s).count;
    if (from > n) from = 1;
    if (to < from) to = from;
    _rebuildWords();
    _initSpeech();
  }

  @override
  void dispose() {
    _endTimer?.cancel();
    _want = false;
    _speech.cancel();
    super.dispose();
  }

  void _rebuildWords() {
    final q = app.quran;
    _vw = [for (var i = from; i <= to; i++) words(q.text(AyahRef(s, i)))];
    _flat = [for (final v in _vw) ...v];
    _off = [];
    var o = 0;
    for (final v in _vw) {
      _off.add(o);
      o += v.length;
    }
  }

  void _resetSession() {
    _endTimer?.cancel();
    _want = false;
    _speech.cancel();
    _final = '';
    _partial = '';
    _res = null;
    _finished = false;
    _saved = false;
    _gain = 0;
    _error = null;
    _listening = false;
    _hinted.clear();
  }

  Future<void> _initSpeech() async {
    setState(() => _checking = true);
    var ok = false;
    try {
      ok = await _speech.initialize(onStatus: _onStatus, onError: _onError);
      if (ok) {
        final locales = await _speech.locales();
        String? pick;
        for (final l in locales) {
          final id = l.localeId.toLowerCase().replaceAll('_', '-');
          if (id == 'ar-sa') pick = l.localeId;
        }
        pick ??= locales.where((l) => l.localeId.toLowerCase().startsWith('ar')).map((l) => l.localeId).firstOrNull;
        _locale = pick ?? 'ar-SA';
      }
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _ready = ok;
      _checking = false;
    });
  }

  void _onError(dynamic e) {
    if (!mounted) return;
    final msg = '${e.errorMsg ?? e}';
    if (msg.contains('no_match') || msg.contains('speech_timeout')) return;
    setState(() {
      _error = msg.contains('not-allowed') || msg.contains('permission')
          ? 'Izin mikrofon ditolak. Izinkan mikrofon untuk situs/aplikasi ini lalu coba lagi.'
          : 'Pengenalan suara bermasalah ($msg).';
      _want = false;
      _listening = false;
    });
  }

  void _onStatus(String st) {
    if (!mounted) return;
    setState(() => _listening = st == 'listening');
    if ((st == 'done' || st == 'notListening') && _want && !_finished) {
      Future.delayed(const Duration(milliseconds: 350), _listen);
    }
  }

  void _listen() {
    if (!_want || !mounted || _speech.isListening) return;
    _speech.listen(
      onResult: _onResult,
      localeId: _locale,
      listenFor: const Duration(minutes: 5),
      pauseFor: const Duration(seconds: 12),
      listenOptions: stt.SpeechListenOptions(
        partialResults: true,
        cancelOnError: false,
        listenMode: stt.ListenMode.dictation,
      ),
    );
  }

  void _onResult(SpeechRecognitionResult r) {
    if (!mounted || _finished) return;
    if (r.finalResult) {
      _final = '$_final ${r.recognizedWords}'.trim();
      _partial = '';
    } else {
      _partial = r.recognizedWords;
    }
    _recompute();
  }

  RecitationResult _align() =>
      alignRecitation(_flat, '$_final $_partial'.trim(), threshold: _thr[_strict]);

  void _recompute() {
    final res = _align();
    setState(() => _res = res);
    _endTimer?.cancel();
    if (res.reachedEnd) {
      _endTimer = Timer(const Duration(milliseconds: 1600), _finish);
    }
  }

  Future<void> _start() async {
    _resetSession();
    setState(() => _want = true);
    _listen();
  }

  Future<void> _stopByUser() async {
    _endTimer?.cancel();
    _want = false;
    await _speech.stop();
    if (_res != null && !_finished) {
      await _finish();
    } else if (mounted) {
      setState(() => _listening = false);
    }
  }

  List<_Outcome> _outcomes(RecitationResult res) {
    final out = <_Outcome>[];
    for (var k = 0; k < _vw.length; k++) {
      final start = _off[k];
      final len = _vw[k].length;
      var total = 0, correct = 0;
      var pending = false, hinted = false;
      for (var i = start; i < start + len; i++) {
        final st = res.status[i];
        if (st == WordStatus.ignored) continue;
        total++;
        if (st == WordStatus.correct) correct++;
        if (st == WordStatus.pending) pending = true;
        if (_hinted.contains(i)) hinted = true;
      }
      final reached = !pending && total > 0;
      out.add(_Outcome(from + k, reached, reached && correct / total >= 0.85, hinted, correct, total));
    }
    return out;
  }

  Future<void> _finish() async {
    if (_finished || !mounted) return;
    _want = false;
    _endTimer?.cancel();
    await _speech.stop();
    final res = _align();
    final outs = _outcomes(res).where((o) => o.reached).toList();
    var gain = 0;
    if (!_saved && outs.isNotEmpty) {
      _saved = true;
      if (setoran) {
        gain = app.recordSetoran(s, from, to, [for (final o in outs) (AyahRef(s, o.ayah), o.ok, o.hinted)]);
      } else {
        for (final o in outs) {
          app.recordRecitation(AyahRef(s, o.ayah), o.ok);
          if (o.ok) gain += 12;
        }
      }
    }
    if (mounted) {
      setState(() {
        _res = res;
        _finished = true;
        _listening = false;
        _gain = gain;
      });
    }
  }

  void _hint() {
    final res = _res;
    var idx = 0;
    if (res != null) {
      idx = res.status.indexWhere((e) => e == WordStatus.pending);
      if (idx < 0) return;
    }
    setState(() => _hinted.add(idx));
  }

  void _setRange(int ns, int nf, int nt) {
    setState(() {
      _resetSession();
      s = ns;
      from = nf;
      to = nt;
      _rebuildWords();
    });
  }

  void _next() {
    final q = app.quran;
    final len = to - from;
    var nf = to + 1;
    var ns = s;
    if (nf > q.surah(s).count) {
      if (s >= 114) return;
      ns = s + 1;
      nf = 1;
    }
    final nt = (nf + len).clamp(nf, q.surah(ns).count);
    _setRange(ns, nf, nt);
  }

  Color _bg(WordStatus st) {
    switch (st) {
      case WordStatus.correct:
        return C.emeraldSoft;
      case WordStatus.wrong:
        return C.badSoft;
      case WordStatus.skipped:
        return const Color(0xFFFFEFD0);
      default:
        return Colors.white;
    }
  }

  Color _border(WordStatus st) {
    switch (st) {
      case WordStatus.correct:
        return C.emerald;
      case WordStatus.wrong:
        return C.bad;
      case WordStatus.skipped:
        return const Color(0xFFE08A00);
      default:
        return C.creamDeep;
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = app.quran;
    final surah = q.surah(s);
    final res = _res;
    final status = res?.status ?? List<WordStatus>.filled(_flat.length, WordStatus.pending);
    final heardText = '$_final $_partial'.trim();
    final maxTo = (from + 19) > surah.count ? surah.count : (from + 19);

    return Scaffold(
      appBar: AppBar(title: Text(setoran ? 'Setoran Hafalan' : 'Simak Bacaan', style: const TextStyle(fontWeight: FontWeight.w800))),
      body: Constrained(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Baca (lihat teks)'), icon: Icon(Icons.menu_book_outlined)),
                ButtonSegment(value: true, label: Text('Setoran (hafalan)'), icon: Icon(Icons.psychology_outlined)),
              ],
              selected: {setoran},
              onSelectionChanged: (v) => setState(() {
                _resetSession();
                setoran = v.first;
              }),
              style: SegmentedButton.styleFrom(selectedBackgroundColor: C.emeraldSoft, selectedForegroundColor: C.emeraldDark),
            ),
            const SizedBox(height: 10),
            if (setoran)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('Teks disembunyikan. Bacalah dari hafalan. Setoran yang sesuai langsung menjadikan ayat "lancar" dan mengisi Target Hafalan.',
                    style: TextStyle(color: C.muted, fontSize: 13)),
              ),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(children: [
                Expanded(
                  flex: 5,
                  child: DropdownButton<int>(
                    isExpanded: true, underline: const SizedBox(), value: s,
                    items: [for (final x in q.surahs) DropdownMenuItem(value: x.number, child: Text('${x.number}. ${x.latin}', overflow: TextOverflow.ellipsis))],
                    onChanged: (v) => v == null ? null : _setRange(v, 1, 1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: DropdownButton<int>(
                    isExpanded: true, underline: const SizedBox(), value: from,
                    items: [for (var i = 1; i <= surah.count; i++) DropdownMenuItem(value: i, child: Text('Dari $i'))],
                    onChanged: (v) => v == null ? null : _setRange(s, v, v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: DropdownButton<int>(
                    isExpanded: true, underline: const SizedBox(), value: to,
                    items: [for (var i = from; i <= maxTo; i++) DropdownMenuItem(value: i, child: Text('Ke $i'))],
                    onChanged: (v) => v == null ? null : _setRange(s, from, v),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Row(children: [
              const Text('Kepekaan: ', style: TextStyle(color: C.muted)),
              const SizedBox(width: 6),
              Expanded(
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Longgar')),
                    ButtonSegment(value: 1, label: Text('Normal')),
                    ButtonSegment(value: 2, label: Text('Ketat')),
                  ],
                  selected: {_strict},
                  onSelectionChanged: (v) {
                    setState(() => _strict = v.first);
                    if (_final.isNotEmpty || _partial.isNotEmpty) _recompute();
                  },
                  style: SegmentedButton.styleFrom(selectedBackgroundColor: C.emeraldSoft, selectedForegroundColor: C.emeraldDark),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            // Ayat dengan penanda per kata
            for (var k = 0; k < _vw.length; k++) ...[
              AppCard(
                child: Column(children: [
                  Pill('QS. ${surah.latin} : ${from + k}', icon: Icons.menu_book),
                  const SizedBox(height: 10),
                  Wrap(
                    textDirection: TextDirection.rtl,
                    alignment: WrapAlignment.center,
                    spacing: 8, runSpacing: 8,
                    children: [
                      for (var i = 0; i < _vw[k].length; i++) _wordChip(_off[k] + i, _vw[k][i], status[_off[k] + i]),
                    ],
                  ),
                  if (!setoran && app.showTranslation) ...[
                    const SizedBox(height: 8),
                    Text(q.translation(AyahRef(s, from + k)), textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13.5)),
                  ],
                ]),
              ),
              const SizedBox(height: 10),
            ],
            const Wrap(spacing: 14, runSpacing: 4, alignment: WrapAlignment.center, children: [
              _Legend(C.emerald, 'Benar'),
              _Legend(C.bad, 'Salah'),
              _Legend(Color(0xFFE08A00), 'Terlewat'),
            ]),
            const SizedBox(height: 14),
            if (_checking)
              const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: C.emerald)))
            else if (!_ready)
              AppCard(
                color: C.badSoft,
                child: Column(children: [
                  const Text('Pengenalan suara tidak tersedia', style: TextStyle(fontWeight: FontWeight.w800, color: C.bad)),
                  const SizedBox(height: 6),
                  const Text(
                    'Pastikan izin mikrofon diberikan dan gunakan Chrome / Edge (di komputer atau Android), atau aplikasi Android HIFZ. Firefox dan Safari umumnya belum mendukung.',
                    textAlign: TextAlign.center, style: TextStyle(color: C.ink, fontSize: 13.5)),
                  const SizedBox(height: 10),
                  OutlinedButton(onPressed: _initSpeech, child: const Text('Coba lagi')),
                ]),
              )
            else ...[
              Center(
                child: GestureDetector(
                  onTap: _listening || _want ? _stopByUser : _start,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 92, height: 92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: _want ? [C.bad, const Color(0xFF8E2D25)] : [C.emerald, C.emeraldDark]),
                      boxShadow: [BoxShadow(color: (_want ? C.bad : C.emeraldDark).withAlpha(70), blurRadius: _want ? 26 : 14, offset: const Offset(0, 6))],
                    ),
                    child: Icon(_want ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 46),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  _want
                      ? (_listening ? (setoran ? 'Mendengarkan… bacalah dari hafalan' : 'Mendengarkan… bacalah ayat di atas') : 'Menyambungkan…')
                      : (_finished ? 'Selesai' : (setoran ? 'Ketuk mikrofon lalu setor hafalan' : 'Ketuk mikrofon lalu baca ayat')),
                  style: const TextStyle(color: C.muted),
                ),
              ),
              if (setoran && _want && !_finished)
                Center(
                  child: TextButton.icon(
                    onPressed: _hint,
                    icon: const Icon(Icons.lightbulb_outline),
                    label: const Text('Intip kata berikutnya'),
                  ),
                ),
            ],
            if (_error != null)
              Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w600))),
            if (heardText.isNotEmpty && (!setoran || _finished)) ...[
              const SectionTitle('Yang terdengar'),
              AppCard(
                color: C.cream,
                child: SizedBox(width: double.infinity, child: ArabicText(heardText, size: 22, height: 1.8, color: C.muted)),
              ),
            ],
            if (_finished && res != null) ..._resultSection(res),
          ],
        ),
      ),
    );
  }

  Widget _wordChip(int i, String w, WordStatus st) {
    final show = !setoran || _finished || st != WordStatus.pending || _hinted.contains(i);
    final hiddenLen = normalizeArabic(w).length.clamp(2, 8);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: _bg(st),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border(st), width: 1.5),
      ),
      child: show
          ? Text(w, textDirection: TextDirection.rtl, style: arabicStyle(app.arabicSize, height: 1.8, color: _hinted.contains(i) && st == WordStatus.pending ? C.gold : C.ink))
          : Text('•' * hiddenLen, style: TextStyle(fontSize: app.arabicSize * 0.7, height: 1.9, color: C.muted, letterSpacing: 2)),
    );
  }

  List<Widget> _resultSection(RecitationResult res) {
    final outs = _outcomes(res);
    final reachedOuts = outs.where((o) => o.reached).toList();
    final okCount = reachedOuts.where((o) => o.ok).length;
    final allOk = reachedOuts.isNotEmpty && okCount == outs.length;
    // kata salah / terlewat beserta nomor ayatnya
    final wrongIdx = [
      for (var i = 0; i < res.status.length; i++)
        if (res.status[i] == WordStatus.wrong || res.status[i] == WordStatus.skipped) i
    ];
    int ayahOf(int i) {
      var k = 0;
      for (var j = 0; j < _off.length; j++) {
        if (i >= _off[j]) k = j;
      }
      return from + k;
    }

    final title = reachedOuts.isEmpty
        ? 'Belum ada ayat yang selesai dibaca'
        : allOk
            ? (setoran ? 'Setoran diterima! Ayat masuk Target Hafalan' : 'Bacaanmu sesuai!')
            : '$okCount dari ${outs.length} ayat sesuai';
    return [
      const SizedBox(height: 14),
      AppCard(
        color: allOk ? C.emeraldSoft : C.goldSoft,
        border: allOk ? C.emerald : C.gold,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(allOk ? Icons.check_circle : Icons.info_outline, color: allOk ? C.emerald : C.emeraldDark, size: 30),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.emeraldDark))),
          ]),
          const SizedBox(height: 8),
          for (final o in outs)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Icon(!o.reached ? Icons.remove_circle_outline : (o.ok ? Icons.check : Icons.close),
                    size: 18, color: !o.reached ? C.muted : (o.ok ? C.emerald : C.bad)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ayat ${o.ayah}: ${!o.reached ? 'belum selesai dibaca (tidak dinilai)' : '${o.correct}/${o.total} kata benar${o.ok && o.hinted ? ' (memakai petunjuk, belum menjadikan lancar)' : ''}'}',
                    style: const TextStyle(color: C.emeraldDark, fontSize: 13.5)),
                ),
              ]),
            ),
          if (_gain > 0) ...[
            const SizedBox(height: 6),
            Text('+$_gain XP', style: const TextStyle(fontWeight: FontWeight.w800, color: C.emerald)),
          ],
        ]),
      ),
      if (wrongIdx.isNotEmpty) ...[
        const SectionTitle('Koreksi'),
        AppCard(
          child: Column(children: [
            for (final i in wrongIdx)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  SizedBox(width: 56, child: Text('Ayat ${ayahOf(i)}', style: const TextStyle(color: C.muted, fontSize: 12))),
                  Expanded(
                    child: Text(
                      res.status[i] == WordStatus.skipped ? 'Terlewat' : 'Terdengar: ${res.heard[i] ?? '-'}',
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.start,
                      style: TextStyle(color: res.status[i] == WordStatus.skipped ? const Color(0xFFE08A00) : C.bad, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Icon(Icons.arrow_back, size: 16, color: C.muted),
                  const SizedBox(width: 10),
                  Text(_flat[i], textDirection: TextDirection.rtl, style: arabicStyle(26, height: 1.6, color: C.emeraldDark)),
                ]),
              ),
          ]),
        ),
      ],
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: _start, child: const Text('Ulangi'))),
        const SizedBox(width: 10),
        Expanded(child: FilledButton(onPressed: _next, child: const Text('Lanjut'))),
      ]),
      const SizedBox(height: 10),
      const Text(
        'Catatan: pengenal suara hanya memeriksa kata (huruf), bukan harakat, mad, atau tajwid. Setoran di aplikasi adalah latihan mandiri; tetap setorkan hafalan ke guru.',
        textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 12)),
    ];
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  const _Legend(this.color, this.text);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color.withAlpha(60), border: Border.all(color: color, width: 1.5), borderRadius: BorderRadius.circular(4))),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontSize: 12, color: C.muted)),
      ]);
}
