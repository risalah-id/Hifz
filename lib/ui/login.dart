import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _hide = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  String _msg(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'Format email tidak valid.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Email atau kata sandi salah.';
        case 'email-already-in-use':
          return 'Email ini sudah terdaftar. Silakan masuk.';
        case 'weak-password':
          return 'Kata sandi minimal 6 karakter.';
        case 'too-many-requests':
          return 'Terlalu banyak percobaan. Coba lagi beberapa saat.';
        case 'network-request-failed':
          return 'Tidak ada koneksi internet.';
        case 'popup-closed-by-user':
        case 'cancelled-popup-request':
          return 'Login Google dibatalkan.';
        case 'popup-blocked':
          return 'Pop-up diblokir browser. Izinkan pop-up lalu coba lagi.';
        case 'unauthorized-domain':
          return 'Domain situs belum diizinkan di Firebase (Authorized domains).';
        case 'operation-not-allowed':
          return 'Metode login ini belum diaktifkan di Firebase.';
      }
      return 'Gagal masuk (${e.code}).';
    }
    return 'Terjadi kesalahan. Coba lagi.';
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => _error = _msg(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() => _run(() async {
        final provider = GoogleAuthProvider();
        if (kIsWeb) {
          await FirebaseAuth.instance.signInWithPopup(provider);
        } else {
          await FirebaseAuth.instance.signInWithProvider(provider);
        }
      });

  Future<void> _submit() => _run(() async {
        final email = _email.text.trim();
        final pass = _pass.text;
        if (email.isEmpty || pass.isEmpty) {
          throw FirebaseAuthException(code: 'invalid-credential');
        }
        if (_register) {
          final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: pass);
          final n = _name.text.trim();
          if (n.isNotEmpty) await cred.user?.updateDisplayName(n);
        } else {
          await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: pass);
        }
      });

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() {
        _error = 'Isi email dulu, lalu ketuk "Lupa kata sandi".';
        _info = null;
      });
      return;
    }
    await _run(() async {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) setState(() => _info = 'Tautan reset kata sandi dikirim ke $email.');
    });
  }

  InputDecoration _dec(String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: C.emerald),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: C.creamDeep)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: C.creamDeep)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Constrained(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                Container(
                  width: 92, height: 92,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [C.emerald, C.emeraldDark]),
                    boxShadow: [BoxShadow(color: Color(0x40064B37), blurRadius: 16, offset: Offset(0, 8))],
                  ),
                  child: const Icon(Icons.menu_book_rounded, color: C.gold, size: 48),
                ),
                const SizedBox(height: 14),
                const Text('HIFZ', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 6, color: C.emeraldDark)),
                const ArabicText('مُرَاجَعَةُ الْقُرْآنِ', size: 24, color: C.gold, height: 1.6),
                const SizedBox(height: 4),
                const Text('Murojaah Al-Qur\'an yang menyenangkan', style: TextStyle(color: C.muted)),
                const SizedBox(height: 24),
                AppCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(_register ? 'Buat Akun' : 'Masuk',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: C.emeraldDark)),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _google,
                      icon: const Icon(Icons.g_mobiledata_rounded, size: 34),
                      label: const Text('Lanjutkan dengan Google'),
                    ),
                    const SizedBox(height: 14),
                    const Row(children: [
                      Expanded(child: Divider()),
                      Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text('atau email', style: TextStyle(color: C.muted, fontSize: 12.5))),
                      Expanded(child: Divider()),
                    ]),
                    const SizedBox(height: 14),
                    if (_register) ...[
                      TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: _dec('Nama', Icons.person_outline)),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: _dec('Email', Icons.mail_outline),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pass,
                      obscureText: _hide,
                      onSubmitted: (_) => _busy ? null : _submit(),
                      decoration: _dec('Kata sandi', Icons.lock_outline).copyWith(
                        suffixIcon: IconButton(
                          icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                          onPressed: () => setState(() => _hide = !_hide),
                        ),
                      ),
                    ),
                    if (!_register)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(onPressed: _busy ? null : _forgot, child: const Text('Lupa kata sandi?')),
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 6),
                        child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w600)),
                      ),
                    if (_info != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 6),
                        child: Text(_info!, textAlign: TextAlign.center, style: const TextStyle(color: C.emerald, fontWeight: FontWeight.w600)),
                      ),
                    const SizedBox(height: 6),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                          : Text(_register ? 'Daftar' : 'Masuk'),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _busy ? null : () => setState(() {
                    _register = !_register;
                    _error = null;
                    _info = null;
                  }),
                  child: Text(_register ? 'Sudah punya akun? Masuk' : 'Belum punya akun? Daftar'),
                ),
                const Text('Progres hafalanmu tersimpan di akun dan ikut ke perangkat lain.',
                    textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 12.5)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
