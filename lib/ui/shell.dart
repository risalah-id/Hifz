import 'package:flutter/material.dart';
import 'home.dart';
import 'play.dart';
import 'reader.dart';
import 'stats.dart';
import 'theme.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;
  void go(int i) => setState(() => _i = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onGo: go),
      const PlayScreen(),
      const ReaderScreen(),
      const StatsScreen(),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _i, children: pages)),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: C.goldSoft,
        selectedIndex: _i,
        onDestinationSelected: go,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: C.emerald), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.sports_esports_outlined), selectedIcon: Icon(Icons.sports_esports, color: C.emerald), label: 'Main'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book, color: C.emerald), label: "Al-Qur'an"),
          NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights, color: C.emerald), label: 'Statistik'),
        ],
      ),
    );
  }
}
