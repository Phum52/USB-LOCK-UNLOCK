import 'package:flutter/material.dart';
import 'pages.dart';
import 'state.dart';
import 'ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FlashLockApp());
}

class FlashLockApp extends StatefulWidget {
  const FlashLockApp({super.key});
  @override
  State<FlashLockApp> createState() => _FlashLockAppState();
}

class _FlashLockAppState extends State<FlashLockApp> {
  final state = AppState();

  @override
  void initState() {
    super.initState();
    state.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final p = kPals[state.palette];
          return MaterialApp(
            title: 'FlashLock',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              brightness: Brightness.dark,
              useMaterial3: true,
              scaffoldBackgroundColor: const Color(0xFF0B0A12),
              colorScheme: ColorScheme.fromSeed(seedColor: p.a, brightness: Brightness.dark, secondary: p.b),
            ),
            home: const Gate(),
          );
        },
      ),
    );
  }
}

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    final s = Scope.read(context);
    if (st == AppLifecycleState.resumed) s.busy = false;
    if (st == AppLifecycleState.paused && !s.busy && s.unlocked) s.lock();
  }

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    Widget w;
    if (!s.loaded) {
      w = const Scaffold(key: ValueKey('load'), body: Center(child: CircularProgressIndicator()));
    } else if (s.pinHash == null) {
      w = const PinScreen(key: ValueKey('setup'), setup: true);
    } else if (!s.unlocked) {
      w = const PinScreen(key: ValueKey('lock'), setup: false);
    } else {
      w = const Shell(key: ValueKey('shell'));
    }
    return AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: w);
  }
}
