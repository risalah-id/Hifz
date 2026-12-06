import 'package:flutter/material.dart';

class C {
  static const emerald = Color(0xFF0B6B4F);
  static const emeraldDark = Color(0xFF064B37);
  static const emeraldSoft = Color(0xFFDFF1E8);
  static const cream = Color(0xFFFBF6E8);
  static const creamDeep = Color(0xFFF1E8CF);
  static const gold = Color(0xFFC9A227);
  static const goldSoft = Color(0xFFF6EBC4);
  static const ink = Color(0xFF1B2B25);
  static const muted = Color(0xFF6B7A72);
  static const bad = Color(0xFFC0463B);
  static const badSoft = Color(0xFFF9E1DE);
}

/// Font Al-Qur'an: Traditional Arabic (lihat README untuk memasang file font berlisensi).
const String kQuranFont = 'TraditionalArabic';
const List<String> kQuranFallback = ['Traditional Arabic', 'Amiri'];

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: C.emerald,
    primary: C.emerald,
    secondary: C.gold,
    surface: Colors.white,
    brightness: Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.cream,
    appBarTheme: const AppBarTheme(
      backgroundColor: C.cream,
      foregroundColor: C.emeraldDark,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.emerald,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.emerald,
        minimumSize: const Size(0, 52),
        side: const BorderSide(color: C.emerald, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

TextStyle arabicStyle(double size, {Color color = C.ink, double height = 2.0}) => TextStyle(
      fontFamily: kQuranFont,
      fontFamilyFallback: kQuranFallback,
      fontSize: size,
      height: height,
      color: color,
    );

/// Teks Arab RTL.
class ArabicText extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final TextAlign align;
  final double height;
  const ArabicText(this.text,
      {super.key, this.size = 28, this.color = C.ink, this.align = TextAlign.center, this.height = 2.0});
  @override
  Widget build(BuildContext context) => Text(
        text,
        textDirection: TextDirection.rtl,
        textAlign: align,
        style: arabicStyle(size, color: color, height: height),
      );
}

/// Kartu putih membulat dengan bayangan lembut.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final VoidCallback? onTap;
  final Color? border;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = Colors.white,
    this.onTap,
    this.border,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border ?? C.creamDeep),
        boxShadow: [BoxShadow(color: const Color(0x14064B37), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Pemisah ornamen emas.
class GoldDivider extends StatelessWidget {
  const GoldDivider({super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Container(height: 1, color: C.gold.withAlpha(110))),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Icon(Icons.auto_awesome, size: 14, color: C.gold),
        ),
        Expanded(child: Container(height: 1, color: C.gold.withAlpha(110))),
      ]);
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.emeraldDark))),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Lencana kecil (chip) berwarna.
class Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color bg;
  final Color fg;
  const Pill(this.text, {super.key, this.icon, this.bg = C.goldSoft, this.fg = C.emeraldDark});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 4)],
          Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12.5)),
        ]),
      );
}

/// Batasi lebar konten agar nyaman di layar lebar (web/tablet).
class Constrained extends StatelessWidget {
  final Widget child;
  const Constrained({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: child),
      );
}
