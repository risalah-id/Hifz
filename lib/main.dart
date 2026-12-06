import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/quran.dart';
import 'firebase_options.dart';
import 'state.dart';
import 'ui/auth_gate.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));
  var firebaseOk = true;
  try {
    await Firebase.initializeApp(options: kFirebaseOptions);
  } catch (_) {
    firebaseOk = false; // aplikasi tetap jalan tanpa login
  }
  final raw = await rootBundle.loadString('assets/data/quran.json');
  final quran = Quran.fromJson(raw);
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(quran, prefs);
  if (!firebaseOk) state.load();
  runApp(HifzApp(state: state, useLogin: firebaseOk));
}

class HifzApp extends StatelessWidget {
  final AppState state;
  final bool useLogin;
  const HifzApp({super.key, required this.state, required this.useLogin});
  @override
  Widget build(BuildContext context) {
    return Scope(
      state: state,
      child: MaterialApp(
        title: 'HIFZ',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: AuthGate(useLogin: useLogin),
      ),
    );
  }
}
