import 'package:flutter/material.dart';
import '../auth_service.dart';
import '../biometric_service.dart';
import '../widgets/bottom_nav.dart';
import 'package:google_fonts/google_fonts.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _nama = TextEditingController();
  bool _isRegister = false;
  bool _hide = true;
  bool _loading = false;
  String? _err;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _nama.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _err = null);
    if (_email.text.trim().isEmpty || _pass.text.trim().isEmpty) {
      setState(() => _err = 'Email dan password tidak boleh kosong');
      return;
    }
    if (_pass.text.length < 6) {
      setState(() => _err = 'Password minimal 6 karakter');
      return;
    }
    if (_isRegister && _nama.text.trim().isEmpty) {
      setState(() => _err = 'Nama tidak boleh kosong');
      return;
    }

    if (_loading) return;
    setState(() => _loading = true);

    final hasil = _isRegister
        ? await AuthService.register(_nama.text, _email.text, _pass.text)
        : await AuthService.login(_email.text, _pass.text);

    if (!mounted) return;
    setState(() => _loading = false);

    if (!hasil.ok) {
      setState(() => _err = hasil.message);
      return;
    }
    if (!mounted) return;
    Navigator.of(context)
        .pushReplacement(
            MaterialPageRoute(builder: (_) => MainShell(key: mainShellKey)));
  }

  bool _bioBusy = false;

    Future<void> _loginSidikJari() async {
    if (_bioBusy) return;

    final punyaSesi = await AuthService.hasBiometricSession();
    if (!punyaSesi) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Sidik jari belum diaktifkan. Masuk dengan email dulu, lalu nyalakan di Profil.')));
      return;
    }

    setState(() => _bioBusy = true);
    final hasil = await BiometricService.authenticate('Verifikasi sidik jari untuk masuk');
    if (!mounted) return;

    if (!hasil.success) {
      setState(() => _bioBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hasil.message)));
      return;
    }

    final loginResult = await AuthService.loginWithBiometrics();
    
    if (!mounted) return;
    setState(() => _bioBusy = false);

    if (!loginResult.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(loginResult.message)));
      return;
    }
    
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => MainShell(key: mainShellKey)));
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;

    const primaryColor = Color(0xFFC47959);
    const bgColor = Color(0xFFFAF2EA);
    const textBrown = Color(0xFF3B2418);

    return Scaffold(
      backgroundColor: bgColor,
      body: SingleChildScrollView(
        child: Column(
          children: [
            SizedBox(
              height: h * 0.48,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/malioboro.jpg', 
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        Container(color: Colors.brown.shade200),
                  ),
                  Container(color: Colors.black.withOpacity(0.4)),

                  Positioned(
                    top: 50,
                    left: 24,
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          child: Center(
                            child: Text(
                              'R',
                              style: GoogleFonts.playfairDisplay(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Rasa Jogja',
                          style: GoogleFonts.playfairDisplay(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Positioned(
                    bottom: 50,
                    left: 24,
                    right: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Jelajahi rasa.\nSimpan ceritanya.',
                          style: GoogleFonts.playfairDisplay(
                            color: Colors.white,
                            fontSize: 44,
                            fontWeight: FontWeight.w900, 
                            height: 1.05, 
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Panduan kuliner tradisional Yogyakarta',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Transform.translate(
              offset: const Offset(0, -30),
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                decoration: const BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isRegister ? 'BUAT AKUN BARU' : 'SUGENG RAWUH',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        letterSpacing: 2,
                        color: primaryColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isRegister
                          ? 'Mulai perjalananmu'
                          : 'Masuk ke Rasa Jogja',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: textBrown,
                      ),
                    ),
                    const SizedBox(height: 24),

                    if (_isRegister) ...[
                      _field(_nama, 'Nama lengkap', false),
                      const SizedBox(height: 14),
                    ],
                    _field(_email, 'naya@contoh.id', false),
                    const SizedBox(height: 14),

                    TextField(
                      controller: _pass,
                      obscureText: _hide,
                      style: GoogleFonts.poppins(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Kata sandi',
                        hintStyle: GoogleFonts.poppins(
                            color: Colors.grey, fontSize: 14),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        suffixIcon: TextButton(
                          onPressed: () => setState(() => _hide = !_hide),
                          child: Text(
                            _hide ? 'Lihat' : 'Sembunyi',
                            style: GoogleFonts.poppins(
                              color: primaryColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        Icon(Icons.lock_outline, size: 14, color: Colors.grey),
                        SizedBox(width: 6),
                        Text(
                          'Kata sandi diamankan dengan enkripsi BCrypt',
                          style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                              fontFamily: 'Poppins'),
                        ),
                      ],
                    ),

                    if (_err != null) ...[
                      const SizedBox(height: 12),
                      Text(_err!,
                          style: GoogleFonts.poppins(
                              color: Colors.red, fontSize: 13)),
                    ],

                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          elevation: 2,
                          shadowColor: primaryColor.withOpacity(0.4),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30)),
                        ),
                        onPressed: _loading ? null : _submit,
                        child: Text(
                          _loading
                              ? 'Memproses...'
                              : (_isRegister ? 'Daftar & masuk' : 'Masuk'),
                          style: GoogleFonts.poppins(
                              fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textBrown,
                          side: BorderSide(color: primaryColor, width: 1.5),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30)),
                        ),
                        onPressed: _loginSidikJari,
                        icon: Icon(Icons.fingerprint,
                            size: 22, color: primaryColor),
                        label: Text(
                          'Masuk dengan sidik jari',
                          style: GoogleFonts.poppins(
                              fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),
                    Center(
                      child: TextButton(
                        onPressed: () => setState(() {
                          _isRegister = !_isRegister;
                          _err = null;
                        }),
                        child: Text(
                          _isRegister
                              ? 'Sudah punya akun? Masuk'
                              : 'Belum punya akun? Daftar',
                          style: GoogleFonts.poppins(
                            color: primaryColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String hint, bool obscure) {
    return TextField(
      controller: c,
      obscureText: obscure,
      style: GoogleFonts.poppins(fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.poppins(color: Colors.grey, fontSize: 14),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}