import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../state.dart';
import 'login.dart';
import 'shell.dart';
import 'theme.dart';

/// Menentukan layar: login, atau aplikasi bila sudah masuk (sesi tersimpan otomatis).
class AuthGate extends StatefulWidget {
  final bool useLogin;
  const AuthGate({super.key, required this.useLogin});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<User?>? _sub;
  late AppState app;
  bool _init = false;
  bool _loading = true;
  User? _user;
  String? _attached;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    app = Scope.of(context);
    if (!widget.useLogin) {
      _loading = false;
      return;
    }
    _sub = FirebaseAuth.instance.authStateChanges().listen(_onUser);
  }

  Future<void> _onUser(User? u) async {
    if (u == null) {
      _attached = null;
      app.detachUser();
      if (mounted) {
        setState(() {
          _user = null;
          _loading = false;
        });
      }
      return;
    }
    if (u.uid == _attached) return;
    _attached = u.uid;
    if (mounted) setState(() => _loading = true);
    await app.attachUser(u.uid);
    if (mounted) {
      setState(() {
        _user = u;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.useLogin) return const Shell();
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('HIFZ', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, letterSpacing: 6, color: C.emeraldDark)),
            SizedBox(height: 16),
            CircularProgressIndicator(color: C.emerald),
          ]),
        ),
      );
    }
    if (_user == null) return const LoginScreen();
    return const Shell();
  }
}
