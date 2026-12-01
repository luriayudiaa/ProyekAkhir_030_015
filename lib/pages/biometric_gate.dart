import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../auth_service.dart';
import '../biometric_service.dart';
import '../widgets/bottom_nav.dart';
import 'login_page.dart';

class BiometricGate extends StatefulWidget {
  const BiometricGate({super.key});
  @override
  State<BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends State<BiometricGate> {
  static const _primary = Color(0xFFC47959);
  static const _bg = Color(0xFFFAF2EA);
  static const _dark = Color(0xFF3B2418);

  bool _busy = false;
  String? _pesan;
  String _nama = '';

  @override
  void initState() {
    super.initState();
    _loadNama();
    WidgetsBinding.instance.addPostFrameCallback((_) => _verifikasi());
  }

  Future<void> _loadNama() async {
    final user = await AuthService.currentUser();
    if (!mounted) return;
    setState(() => _nama = (user?['nama'] ?? '').toString());
  }

  Future<void> _verifikasi() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _pesan = null;
    });

    final hasil = await BiometricService.authenticate(
        'Verifikasi sidik jari untuk membuka Rasa Jogja');
    if (!mounted) return;

    if (hasil.success) {
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => MainShell(key: mainShellKey)));
    } else {
      setState(() {
        _busy = false;
        _pesan = hasil.message.isNotEmpty 
            ? hasil.message 
            : 'Sidik jari tidak dikenali. Coba lagi.';
      });
    }
  }

  Future<void> _pakaiPassword() async {  
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginPage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: _primary.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child:
                      const Icon(Icons.fingerprint, size: 52, color: _primary),
                ),
                const SizedBox(height: 24),
                Text('Rasa Jogja',
                    style: GoogleFonts.playfairDisplay(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: _dark)),
                const SizedBox(height: 8),
                Text(
                  _nama.isEmpty
                      ? 'Aplikasi terkunci'
                      : 'Halo, $_nama. Aplikasi terkunci.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                      fontSize: 14, color: Colors.grey.shade700),
                ),
                if (_pesan != null) ...[
                  const SizedBox(height: 16),
                  Text(_pesan!,
                      textAlign: TextAlign.center,
                      style:
                          GoogleFonts.poppins(fontSize: 12, color: Colors.red)),
                ],
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30)),
                    ),
                    onPressed: _busy ? null : _verifikasi,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.fingerprint),
                    label: Text('Buka dengan sidik jari',
                        style: GoogleFonts.poppins(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _busy ? null : _pakaiPassword,
                  child: Text('Masuk dengan kata sandi',
                      style: GoogleFonts.poppins(
                          color: _primary, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}