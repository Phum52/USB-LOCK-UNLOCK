import 'dart:ui';
import 'package:flutter/material.dart';
import 'state.dart';

class Pal {
  final String th, en;
  final Color a, b;
  const Pal(this.th, this.en, this.a, this.b);
}

const kPals = [
  Pal('ม่วง-เหลือง', 'Purple-Gold', Color(0xFFB388FF), Color(0xFFFFD966)),
  Pal('น้ำเงินพาสเทล', 'Pastel Blue', Color(0xFF8EC5FF), Color(0xFFC3B6FF)),
  Pal('แดงพาสเทล', 'Pastel Red', Color(0xFFFF8F9C), Color(0xFFFFC9A0)),
  Pal('เขียว-เหลือง', 'Green-Yellow', Color(0xFF7EE0A0), Color(0xFFF5E960)),
];

class Scope extends InheritedNotifier<AppState> {
  const Scope({super.key, required AppState state, required super.child}) : super(notifier: state);
  static AppState of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;
  static AppState read(BuildContext c) => c.getInheritedWidgetOfExactType<Scope>()!.notifier!;
}

Pal palOf(BuildContext c) => kPals[Scope.of(c).palette];

String fmt(num b) {
  const u = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = b.toDouble();
  var i = 0;
  while (v >= 1024 && i < 4) { v /= 1024; i++; }
  return '${v.toStringAsFixed(i < 2 ? 0 : 1)} ${u[i]}';
}

class AppBg extends StatelessWidget {
  final Widget child;
  const AppBg({super.key, required this.child});

  Widget _blob(Color c) => Container(
        width: 400,
        height: 400,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [c.withAlpha(110), c.withAlpha(0)]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return Stack(children: [
      Positioned.fill(child: Container(color: const Color(0xFF0B0A12))),
      Positioned(top: -150, left: -130, child: _blob(p.a)),
      Positioned(bottom: -170, right: -150, child: _blob(p.b)),
      Positioned.fill(child: child),
    ]);
  }
}

class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;
  const Glass({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.radius = 24, this.onTap});

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: r,
            child: Ink(
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Colors.white.withAlpha(38), Colors.white.withAlpha(12)],
                ),
                border: Border.all(color: Colors.white.withAlpha(46)),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class PaletteGrid extends StatelessWidget {
  const PaletteGrid({super.key});
  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (var i = 0; i < kPals.length; i++)
          GestureDetector(
            onTap: () => s.setPalette(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 140,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: Colors.white.withAlpha(14),
                border: Border.all(
                  color: s.palette == i ? kPals[i].a : Colors.white.withAlpha(30),
                  width: s.palette == i ? 2 : 1,
                ),
              ),
              child: Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [kPals[i].a, kPals[i].b]),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(s.lang == 'th' ? kPals[i].th : kPals[i].en,
                      style: const TextStyle(fontSize: 12), maxLines: 2),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}
