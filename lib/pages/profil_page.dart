import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth_service.dart';
import '../biometric_service.dart';
import '../blockchain_service.dart';
import '../notification_service.dart';
import 'login_page.dart';

class ProfilPage extends StatefulWidget {
  const ProfilPage({super.key});

  @override
  State<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends State<ProfilPage> with WidgetsBindingObserver {
  static const Color bgColor = Color(0xFFFAF2EA);
  static const Color primary = Color(0xFFB26B4A);
  static const Color darkBrown = Color(0xFF3B2418);
  static const Color goldColor = Color(0xFFE3C28F);

  Map<String, dynamic>? _user;
  final SupabaseClient _supabase = Supabase.instance.client;

  bool _bio = false;
  bool _notif = true;
  bool _isUploadingFoto = false;
  bool _isLoading = true;
  bool _isLoadingLevel = false;
  bool _isUpdatingNama = false;

  Uint8List? _fotoBytes;
  int _jumlahStempel = 0;

  String _mataUang = 'IDR';
  String _zonaWaktu = 'WIB';

  Timer? _levelRefreshTimer;

  String get _levelPaspor {
    if (_jumlahStempel >= 10) return 'Master Kuliner';
    if (_jumlahStempel >= 6) return 'Penjelajah Rasa';
    if (_jumlahStempel >= 3) return 'Pencicip Kuliner';
    return 'Pemula';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _loadUserData();
    _loadBioSetting();
    _loadPreferences();
    _loadLevelPaspor();

    
    _levelRefreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) _loadLevelPaspor();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadUserData();
      _loadLevelPaspor();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _levelRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadLevelPaspor() async {
    if (_isLoadingLevel || !mounted) return;
    _isLoadingLevel = true;

    try {
      final user = await AuthService.currentUser();
      if (user == null) return;

      
      final uid = user['id']?.toString();
      if (uid == null) return;

      final chain = await BlockchainService.getChain(uid);
      if (!mounted) return;

      if (_jumlahStempel != chain.length) {
        setState(() {
          _jumlahStempel = chain.length;
        });
      }
    } catch (e) {
      debugPrint('Gagal memuat level paspor: $e');
    } finally {
      _isLoadingLevel = false;
    }
  }

  Future<void> _loadBioSetting() async {
    final enabled = await AuthService.isBiometricEnabled();
    if (!mounted) return;
    setState(() => _bio = enabled);
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    setState(() {
      final mata = prefs.getString('profile_mata_uang') ?? 'IDR';
      final zona = prefs.getString('profile_zona_waktu') ?? 'WIB';

      _mataUang = ['IDR', 'USD', 'EUR', 'GBP'].contains(mata) ? mata : 'IDR';
      _zonaWaktu = ['WIB', 'WITA', 'WIT', 'London'].contains(zona) ? zona : 'WIB';
      _notif = prefs.getBool('profile_notifikasi') ?? true;
    });
  }

  Future<void> _loadUserData() async {
    try {
      final currentUser = await AuthService.currentUser();

      if (currentUser == null) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        return;
      }

      Uint8List? foto;
      final fotoData = currentUser['foto']?.toString() ?? '';
      if (fotoData.isNotEmpty) {
        try {
          foto = base64Decode(fotoData);
        } catch (_) {
          foto = null;
        }
      }

      if (!mounted) return;

      setState(() {
        _user = Map<String, dynamic>.from(currentUser);
        _fotoBytes = foto;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      debugPrint('Gagal mengambil data profil: $e');
      _showSnackBar('Gagal mengambil data profil.');
    }
  }

  Future<void> _ubahNama() async {
    if (_user == null || _isUpdatingNama) return;

    String namaInput = (_user!['nama'] ?? '').toString();

    final namaBaru = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: bgColor,
              title: Text(
                'Ubah Nama Pengguna',
                style: GoogleFonts.poppins(color: darkBrown, fontWeight: FontWeight.w600),
              ),
              content: TextFormField(
                initialValue: namaInput,
                autofocus: true,
                maxLength: 100,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Nama pengguna',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onChanged: (value) => namaInput = value,
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Batal', style: TextStyle(color: darkBrown)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
                  onPressed: () {
                    final value = namaInput.trim();
                    if (value.isEmpty) return;
                    Navigator.of(dialogContext).pop(value);
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    if (namaBaru == null || namaBaru.trim().isEmpty) return;
    if (!mounted) return;

    setState(() => _isUpdatingNama = true);

    try {
      
      await _supabase.auth.updateUser(
        UserAttributes(data: {'nama': namaBaru.trim()}),
      );

      final updatedUser = Map<String, dynamic>.from(_user!);
      updatedUser['nama'] = namaBaru.trim();

      if (!mounted) return;
      setState(() => _user = updatedUser);

      _showSnackBar('Nama pengguna berhasil diubah.');
    } catch (e) {
      debugPrint('Error update nama: $e');
      _showSnackBar('Gagal mengubah nama pengguna.');
    } finally {
      if (mounted) setState(() => _isUpdatingNama = false);
    }
  }

  Future<void> _pilihFoto() async {
    if (_user == null || _isUploadingFoto) return;

    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 400, 
      imageQuality: 40,
    );

    if (image == null || !mounted) return;

    setState(() => _isUploadingFoto = true);

    try {
      final bytes = await image.readAsBytes();
      final base64Foto = base64Encode(bytes);

      
      await _supabase.auth.updateUser(
        UserAttributes(data: {'foto': base64Foto}),
      );

      final updatedUser = Map<String, dynamic>.from(_user!);
      updatedUser['foto'] = base64Foto;

      if (!mounted) return;
      
      setState(() {
        _user = updatedUser;
        _fotoBytes = bytes;
      });

      _showSnackBar('Foto profil berhasil diperbarui.');
    } catch (e) {
      debugPrint('Error unggah foto: $e');
      _showSnackBar('Gagal mengunggah foto profil. Pastikan ukuran foto tidak terlalu besar.');
    } finally {
      if (mounted) setState(() => _isUploadingFoto = false);
    }
  }

  Future<void> _showPreferensi() async {
    String mataUang = _mataUang;
    String zonaWaktu = _zonaWaktu;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: bgColor,
              title: Text(
                'Preferensi Lokal',
                style: GoogleFonts.poppins(color: darkBrown, fontWeight: FontWeight.w600),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _labelPreferensi('Mata Uang'),
                    DropdownButtonFormField<String>(
                      value: mataUang,
                      isExpanded: true,
                      decoration: _inputDecoration(),
                      items: const [
                        DropdownMenuItem(value: 'IDR', child: Text('IDR - Rupiah')),
                        DropdownMenuItem(value: 'USD', child: Text('USD - Dolar AS')),
                        DropdownMenuItem(value: 'EUR', child: Text('EUR - Euro')),
                        DropdownMenuItem(value: 'GBP', child: Text('GBP - Poundsterling')),
                      ],
                      onChanged: (value) {
                        if (value != null) setDialogState(() => mataUang = value);
                      },
                    ),
                    const SizedBox(height: 16),
                    _labelPreferensi('Zona Waktu'),
                    DropdownButtonFormField<String>(
                      value: zonaWaktu,
                      isExpanded: true,
                      decoration: _inputDecoration(),
                      items: const [
                        DropdownMenuItem(value: 'WIB', child: Text('WIB - UTC+7')),
                        DropdownMenuItem(value: 'WITA', child: Text('WITA - UTC+8')),
                        DropdownMenuItem(value: 'WIT', child: Text('WIT - UTC+9')),
                        DropdownMenuItem(value: 'London', child: Text('London - UTC+0')),
                      ],
                      onChanged: (value) {
                        if (value != null) setDialogState(() => zonaWaktu = value);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Batal', style: TextStyle(color: darkBrown)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
                  onPressed: () async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString('profile_mata_uang', mataUang);
                    await prefs.setString('profile_zona_waktu', zonaWaktu);

                    if (!mounted) return;
                    setState(() {
                      _mataUang = mataUang;
                      _zonaWaktu = zonaWaktu;
                    });

                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                    _showSnackBar('Preferensi berhasil disimpan.');
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _labelPreferensi(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        label,
        style: GoogleFonts.poppins(color: darkBrown, fontWeight: FontWeight.w500),
      ),
    );
  }

  Future<void> _toggleBiometrik(bool value) async {
    if (value) {
      final hasil = await BiometricService.authenticate('Verifikasi untuk mengaktifkan login biometrik');
      if (!hasil.success) {
        _showSnackBar(hasil.message);
        return;
      }

      final berhasil = await AuthService.enableBiometric();
      if (!berhasil) {
        _showSnackBar('Gagal mengaktifkan login biometrik.');
        return;
      }
    } else {
      await AuthService.disableBiometric();
    }

    if (!mounted) return;
    setState(() => _bio = value);
    _showSnackBar(value ? 'Login biometrik diaktifkan.' : 'Login biometrik dinonaktifkan.');
  }

  Future<void> _toggleNotifikasi(bool value) async {
    final prefs = await SharedPreferences.getInstance();

    if (value) {
      final granted = await NotificationService.requestNotificationPermission();
      if (!granted) {
        await prefs.setBool('profile_notifikasi', false);
        if (!mounted) return;
        setState(() => _notif = false);
        _showSnackBar('Izin notifikasi ditolak. Aktifkan lewat pengaturan perangkat.');
        return;
      }
    }

    await prefs.setBool('profile_notifikasi', value);

    if (value) {
      await NotificationService.jadwalkanPengingatHarian();
    } else {
      await NotificationService.batalkanSemua();
    }

    if (!mounted) return;
    setState(() => _notif = value);
    _showSnackBar(value ? 'Notifikasi diaktifkan.' : 'Notifikasi dinonaktifkan.');

    if (value) {
      await NotificationService.showNotification(
        title: 'Notifikasi aktif',
        body: 'Kamu akan diberi tahu saat level paspor naik.',
      );
    }
  }

  void _showInfoAkun() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: bgColor,
          title: Text(
            'Informasi Akun',
            style: GoogleFonts.poppins(color: darkBrown, fontWeight: FontWeight.w600),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Nama Pengguna'),
              Text(
                (_user?['nama'] ?? '-').toString(),
                style: const TextStyle(fontWeight: FontWeight.w600, color: darkBrown),
              ),
              const SizedBox(height: 14),
              const Text('Email'),
              Text(
                (_user?['email'] ?? '-').toString(),
                style: const TextStyle(fontWeight: FontWeight.w600, color: darkBrown),
              ),
              const SizedBox(height: 14),
              const Text('Tanggal Akun Dibuat'),
              Text(
                _formatTanggal(_user?['created_at']),
                style: const TextStyle(fontWeight: FontWeight.w600, color: darkBrown),
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _ubahNama();
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Ubah Nama Pengguna'),
                style: OutlinedButton.styleFrom(foregroundColor: primary),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup', style: TextStyle(color: darkBrown)),
            ),
          ],
        );
      },
    );
  }

  String _formatTanggal(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) {
      return 'Tanggal tidak tersedia';
    }
    try {
      final date = DateTime.parse(value.toString());
      const bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
      return '${date.day} ${bulan[date.month - 1]} ${date.year}';
    } catch (_) {
      return 'Tanggal tidak tersedia';
    }
  }

  String _inisial(String nama) {
    final parts = nama.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'.toUpperCase();
  }

  Future<void> _logout() async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: bgColor,
          title: const Text('Keluar dari Akun?'),
          content: const Text('Kamu perlu login kembali untuk menggunakan akun ini.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal', style: TextStyle(color: darkBrown)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Keluar'),
            ),
          ],
        );
      },
    );

    if (konfirmasi != true) return;

    await AuthService.logout();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: darkBrown,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _tile({required IconData icon, required String title, required String subtitle, required VoidCallback onTap}) {
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: primary.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: primary),
        ),
        title: Text(title, style: GoogleFonts.poppins(color: darkBrown, fontSize: 13, fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: GoogleFonts.poppins(color: Colors.brown.shade400, fontSize: 11)),
        trailing: const Icon(Icons.chevron_right, color: primary),
        onTap: onTap,
      ),
    );
  }

  Widget _switchTile({required IconData icon, required String title, required String subtitle, required bool value, required ValueChanged<bool> onChanged}) {
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        secondary: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: primary.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: primary),
        ),
        title: Text(title, style: GoogleFonts.poppins(color: darkBrown, fontSize: 13, fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: GoogleFonts.poppins(color: Colors.brown.shade400, fontSize: 11)),
        value: value,
        activeThumbColor: primary,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildAvatar(String nama) {
    return Stack(
      children: [
        CircleAvatar(
          radius: 43,
          backgroundColor: Colors.white,
          child: CircleAvatar(
            radius: 39,
            backgroundColor: const Color(0xFFE8C7B5),
            backgroundImage: _fotoBytes != null ? MemoryImage(_fotoBytes!) : null,
            child: _fotoBytes == null
                ? Text(
                    _inisial(nama),
                    style: GoogleFonts.poppins(color: darkBrown, fontSize: 26, fontWeight: FontWeight.w600),
                  )
                : null,
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: InkWell(
            onTap: _isUploadingFoto ? null : _pilihFoto,
            borderRadius: BorderRadius.circular(20),
            child: CircleAvatar(
              radius: 15,
              backgroundColor: darkBrown,
              child: _isUploadingFoto
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.camera_alt, size: 15, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(backgroundColor: bgColor, body: Center(child: CircularProgressIndicator(color: primary)));
    }

    final nama = (_user?['nama'] ?? 'Pengguna').toString();
    final createdAt = _user?['created_at'];

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: RefreshIndicator(
          color: primary,
          onRefresh: () async {
            await _loadUserData();
            await _loadLevelPaspor();
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Text('Profil Saya', style: GoogleFonts.poppins(color: darkBrown, fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(24)),
                child: Column(
                  children: [
                    _buildAvatar(nama),
                    const SizedBox(height: 12),
                    Text(nama, textAlign: TextAlign.center, style: GoogleFonts.poppins(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      'Penjelajah rasa sejak ${_formatTanggal(createdAt)}',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(color: Colors.white.withOpacity(0.9), fontSize: 11),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withOpacity(0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.workspace_premium, color: goldColor, size: 24),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('LEVEL PASPOR', style: GoogleFonts.poppins(fontSize: 9, letterSpacing: 1, color: Colors.white70)),
                              Text(_levelPaspor, style: GoogleFonts.poppins(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                              Text('$_jumlahStempel stempel terkumpul', style: GoogleFonts.poppins(color: Colors.white70, fontSize: 10)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _isUpdatingNama ? null : _ubahNama,
                      icon: _isUpdatingNama
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.edit, size: 16),
                      label: Text(_isUpdatingNama ? 'Menyimpan...' : 'Ubah Nama'),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text('Pengaturan Akun', style: GoogleFonts.poppins(color: darkBrown, fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              _tile(
                icon: Icons.person_outline,
                title: 'Informasi Akun',
                subtitle: 'Lihat nama, email, dan tanggal pendaftaran',
                onTap: _showInfoAkun,
              ),
              _tile(
                icon: Icons.tune,
                title: 'Preferensi Lokal',
                subtitle: '$_mataUang • $_zonaWaktu',
                onTap: _showPreferensi,
              ),
              _switchTile(
                icon: Icons.fingerprint,
                title: 'Login Biometrik',
                subtitle: 'Gunakan autentikasi biometrik saat login',
                value: _bio,
                onChanged: _toggleBiometrik,
              ),
              _switchTile(
                icon: Icons.notifications_none,
                title: 'Notifikasi',
                subtitle: 'Preferensi notifikasi aplikasi',
                value: _notif,
                onChanged: _toggleNotifikasi,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.storage_outlined, color: primary, size: 25),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Penyimpanan Data', style: GoogleFonts.poppins(color: darkBrown, fontSize: 13, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text('Preferensi disimpan di perangkat.', style: GoogleFonts.poppins(color: Colors.brown.shade400, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout),
                  label: const Text('Keluar dari Akun'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade200),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}