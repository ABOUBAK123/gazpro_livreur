import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/constants.dart';
import 'core/api_service.dart';
import 'screens/token_screen.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR', null);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const GazProLivreurApp());
}

class GazProLivreurApp extends StatelessWidget {
  const GazProLivreurApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GazPro Livreur',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: kPrimary, primary: kPrimary),
        useMaterial3: true,
        scaffoldBackgroundColor: kSurface,
        appBarTheme: const AppBarTheme(
          backgroundColor: kPrimary, foregroundColor: Colors.white,
          elevation: 0, centerTitle: false,
        ),
        cardTheme: CardThemeData(
          elevation: 2, color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: kPrimary, foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      home: const _SplashGate(),
    );
  }
}

class _SplashGate extends StatefulWidget {
  const _SplashGate();
  @override State<_SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<_SplashGate> {
  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('livreur_token');
    final name  = prefs.getString('livreur_name') ?? 'Livreur';
    if (!mounted) return;
    if (token != null && token.isNotEmpty) {
      try {
        await ApiService.get('/livreur/$token');
        if (mounted) {
          Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (_) => HomeScreen(token: token, name: name)));
          return;
        }
      } catch (_) {}
    }
    if (mounted) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const TokenScreen()));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: kPrimary,
    body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 90, height: 90,
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(24)),
        child: const Icon(Icons.local_shipping_rounded, color: Colors.white, size: 52),
      ),
      const SizedBox(height: 20),
      const Text('GazPro Livreur', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
      const SizedBox(height: 40),
      const CircularProgressIndicator(color: Colors.white70),
    ])),
  );
}
