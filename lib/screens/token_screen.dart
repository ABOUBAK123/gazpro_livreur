import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants.dart';
import '../core/api_service.dart';
import 'home_screen.dart';

class TokenScreen extends StatefulWidget {
  const TokenScreen({super.key});
  @override State<TokenScreen> createState() => _TokenScreenState();
}

class _TokenScreenState extends State<TokenScreen> {
  final _ctrl    = TextEditingController();
  bool _loading  = false;
  String? _error;

  Future<void> _connect() async {
    final token = _ctrl.text.trim();
    if (token.isEmpty) { setState(() => _error = 'Entrez votre token.'); return; }

    setState(() { _loading = true; _error = null; });
    try {
      final res = await ApiService.get('/livreur/$token');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('livreur_token', token);
      await prefs.setString('livreur_name', res['livreur']['name'] ?? '');
      if (mounted) {
        Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => HomeScreen(token: token, name: res['livreur']['name'] ?? 'Livreur')));
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kSurface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 90, height: 90,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [kPrimary, kPrimaryDk]),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(Icons.local_shipping_rounded, color: Colors.white, size: 48),
              ),
              const SizedBox(height: 24),
              const Text('GazPro Livreur', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: kPrimary)),
              const SizedBox(height: 6),
              const Text('Entrez votre token d\'accès', style: TextStyle(color: Colors.grey, fontSize: 14)),
              const SizedBox(height: 32),

              TextField(
                controller: _ctrl,
                decoration: InputDecoration(
                  labelText: 'Token d\'accès',
                  prefixIcon: const Icon(Icons.key_rounded, color: kPrimary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: kPrimary, width: 2),
                  ),
                  filled: true, fillColor: Colors.white,
                  errorText: _error,
                ),
                onSubmitted: (_) => _connect(),
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _connect,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimary, foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _loading
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Se connecter', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
