import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/database.dart';
import 'screens/compare_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/detail_screens.dart';
import 'screens/meters_screen.dart';
import 'screens/model3d_screen.dart';
import 'screens/review_screen.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await EnergyDatabase.open();
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(db, prefs);
  await state.load();
  runApp(ChangeNotifierProvider.value(value: state, child: const EnergyApp()));
}

class EnergyApp extends StatelessWidget {
  const EnergyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Campus Energy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00796B)),
        useMaterial3: true,
      ),
      locale: const Locale('en', 'GB'),
      supportedLocales: const [Locale('en', 'GB'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  @override
  void initState() {
    super.initState();
    // Reopen the detail screen that was open last time.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = context.read<AppState>();
      if (s.tab != 0) return;
      if (s.openFloorKey != null) {
        openFloor(context, s.openFloorKey!);
      } else if (s.openRoomKey != null) {
        openRoom(context, s.openRoomKey!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    const pages = [
      DashboardScreen(),
      CompareScreen(),
      ReviewScreen(),
      MetersScreen(),
      Model3DScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: s.tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: s.tab,
        onDestinationSelected: s.setTab,
        destinations: [
          const NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Overview'),
          const NavigationDestination(icon: Icon(Icons.compare_arrows), label: 'Compare'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: s.allFlags.isNotEmpty,
              label: Text('${s.allFlags.length}'),
              child: const Icon(Icons.fact_check_outlined),
            ),
            label: 'Review',
          ),
          const NavigationDestination(icon: Icon(Icons.electric_meter_outlined), label: 'Meters'),
          const NavigationDestination(icon: Icon(Icons.view_in_ar), label: '3D Model'),
        ],
      ),
    );
  }
}
