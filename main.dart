import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/quran.dart';
import 'state.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));
  final raw = await rootBundle.loadString('assets/data/quran.json');
  final quran = Quran.fromJson(raw);
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(quran, prefs)..load();
  runApp(HifzApp(state: state));
}

class HifzApp extends StatelessWidget {
  final AppState state;
  const HifzApp({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    return Scope(
      state: state,
      child: MaterialApp(
        title: 'HIFZ',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const Shell(),
      ),
    );
  }
}
