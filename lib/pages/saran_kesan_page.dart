import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SaranKesanPage extends StatefulWidget {
  const SaranKesanPage({super.key});

  @override
  State<SaranKesanPage> createState() => _SaranKesanPageState();
}

class _SaranKesanPageState extends State<SaranKesanPage> {
  static const Color _bg = Color(0xFFFAF2EA);
  static const Color _dark = Color(0xFF3B2418);
  static const Color _primary = Color(0xFFB26B4A);
  static const Color _border = Color(0xFFEBD7C2);

  final TextEditingController _saran = TextEditingController();

  List<dynamic> _riwayatSaran = [];
  bool _loadingSaran = false;
  bool _isSubmitting = false;
  final Set<String> _pesanDiproses = {};

  final _supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _ambilSaran();
  }

  @override
  void dispose() {
    _saran.dispose();
    super.dispose();
  }

  Future<void> _ambilSaran() async {
    if (!mounted) return;
    setState(() => _loadingSaran = true);

    try {
      final user = _supabase.auth.currentUser;
      if (user == null) throw Exception('User tidak ditemukan');

      final response = await _supabase
          .from('saran_kesan')
          .select()
          .order('created_at', ascending: false); 

      if (!mounted) return;
      setState(() {
        _riwayatSaran = response;
      });
    } catch (e) {
      debugPrint('Error mengambil saran: $e');
      if (mounted) _tampilkanPesan('Gagal memuat riwayat: $e');
    } finally {
      if (mounted) setState(() => _loadingSaran = false);
    }
  }

  Future<void> _kirimSaran() async {
    final isiPesan = _saran.text.trim();

    if (isiPesan.isEmpty) {
      _tampilkanPesan('Saran dan kesan tidak boleh kosong.');
      return;
    }

    if (_isSubmitting) return;

    final user = _supabase.auth.currentUser;
    if (user == null) {
      _tampilkanPesan('ID pengguna tidak valid. Silakan login ulang.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final String namaUser = user.userMetadata?['nama'] ?? user.email?.split('@').first ?? 'Anonim';

      await _supabase.from('saran_kesan').insert({
        'user_id': user.id, 
        'nama_user': namaUser,
        'pesan': isiPesan,
      });

      if (!mounted) return;
      _saran.clear();
      _tampilkanPesan('Saran & kesan berhasil disimpan.');
      await _ambilSaran(); 
    } catch (e) {
      debugPrint('Error mengirim saran: $e');
      if (mounted) _tampilkanPesan('Gagal menyimpan pesan. $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _editSaran(Map item) async {
    final id = item['id'];
    final isiLama = item['pesan']?.toString() ?? '';
    final user = _supabase.auth.currentUser;

    if (id == null || user == null) {
      _tampilkanPesan('ID pesan atau pengguna tidak valid.');
      return;
    }

    final isiBaru = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _EditSaranDialog(
        isiAwal: isiLama,
        bg: _bg,
        dark: _dark,
        primary: _primary,
      ),
    );

    if (isiBaru == null || isiBaru == isiLama || !mounted) {
      if (isiBaru == isiLama && isiBaru != null) {
        _tampilkanPesan('Tidak ada perubahan pada pesan.');
      }
      return;
    }

    final key = 'edit-$id';
    if (_pesanDiproses.contains(key)) return;
    setState(() => _pesanDiproses.add(key));

    try {
      await _supabase
          .from('saran_kesan')
          .update({'pesan': isiBaru})
          .eq('id', id)
          .eq('user_id', user.id);

      if (!mounted) return;
      _tampilkanPesan('Pesan berhasil diperbarui.');
      await _ambilSaran();
    } catch (e) {
      debugPrint('Error edit saran: $e');
      if (mounted) _tampilkanPesan('Gagal mengedit pesan.');
    } finally {
      if (mounted) setState(() => _pesanDiproses.remove(key));
    }
  }

  Future<void> _hapusSaran(Map item) async {
    final id = item['id'];
    final user = _supabase.auth.currentUser;

    if (id == null || user == null) {
      _tampilkanPesan('ID pesan atau pengguna tidak valid.');
      return;
    }

    final setuju = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _bg,
        title: Text(
          'Hapus Saran & Kesan?',
          style: GoogleFonts.playfairDisplay(
            color: _dark,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Pesan yang dihapus tidak dapat dikembalikan.',
          style: GoogleFonts.poppins(fontSize: 13, color: _dark),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (setuju != true || !mounted) return;

    final key = 'delete-$id';
    if (_pesanDiproses.contains(key)) return;
    setState(() => _pesanDiproses.add(key));

    try {
      await _supabase
          .from('saran_kesan')
          .delete()
          .eq('id', id)
          .eq('user_id', user.id);

      if (!mounted) return;
      _tampilkanPesan('Pesan berhasil dihapus.');
      await _ambilSaran();
    } catch (e) {
      debugPrint('Error hapus saran: $e');
      if (mounted) _tampilkanPesan('Gagal menghapus pesan.');
    } finally {
      if (mounted) setState(() => _pesanDiproses.remove(key));
    }
  }

  void _tampilkanPesan(String pesan) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(pesan)));
  }

  String _formatTanggal(dynamic tanggal) {
    final value = tanggal?.toString() ?? '';
    if (value.isEmpty) return '-';
    return value.length >= 10 ? value.substring(0, 10) : value;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          'Saran & Kesan',
          style: GoogleFonts.playfairDisplay(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: _dark,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF5B3A2A),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ceritakan pengalamanmu!',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Sampaikan saran dan kesanmu untuk mata kuliah Pemrograman Aplikasi Mobile, sekaligus masukan untuk Rasa Jogja.',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          height: 1.6,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'KIRIM SARAN',
            style: GoogleFonts.poppins(
              fontSize: 11,
              letterSpacing: 1.8,
              fontWeight: FontWeight.bold,
              color: _primary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Apa yang ingin kamu sampaikan?',
            style: GoogleFonts.playfairDisplay(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: _dark,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _saran,
                  maxLines: 5,
                  maxLength: 1000,
                  decoration: InputDecoration(
                    hintText: 'Tuliskan saran dan kesanmu untuk mata kuliah Pemrograman Aplikasi Mobile...',
                    hintStyle: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                    ),
                    filled: true,
                    fillColor: _bg,
                    contentPadding: const EdgeInsets.all(14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: _dark,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _isSubmitting ? null : _kirimSaran,
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 18),
                    label: Text(
                      _isSubmitting ? 'Mengirim...' : 'Kirim tanggapan',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Semua Saran & Kesan',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: _dark,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: _loadingSaran ? null : _ambilSaran,
                icon: const Icon(Icons.refresh, color: _primary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_loadingSaran && _riwayatSaran.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(color: _primary),
              ),
            )
          else if (_riwayatSaran.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _border),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.rate_review_outlined,
                    size: 38,
                    color: _primary.withOpacity(0.8),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Belum ada saran',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _dark,
                    ),
                  ),
                ],
              ),
            )
          else
            ..._riwayatSaran.asMap().entries.map((entry) {
              final dynamic item = entry.value; 
              
              final Map data = item is Map ? item : {};
              final isi = data['pesan']?.toString() ?? '';
              final tanggal = data['created_at'];
              final id = data['id']?.toString() ?? '';
              final namaUser = data['nama_user']?.toString() ?? 'Anonim';
              final pemilikPesanId = data['user_id']?.toString();
              
              final currentUser = _supabase.auth.currentUser;
              final isMyMessage = currentUser?.id == pemilikPesanId;

              final sedangDiproses = _pesanDiproses.contains('edit-$id') ||
                  _pesanDiproses.contains('delete-$id');

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white, 
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: _border),
                  boxShadow: [
                    BoxShadow(
                      color: _dark.withOpacity(0.035),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.chat_bubble_outline,
                          size: 17,
                          color: _primary,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            namaUser,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: _primary,
                            ),
                          ),
                        ),
                        
                        if (isMyMessage) ...[
                          IconButton(
                            tooltip: 'Edit pesan',
                            visualDensity: VisualDensity.compact,
                            onPressed: sedangDiproses
                                ? null
                                : () => _editSaran(data),
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: _primary,
                              size: 20,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Hapus pesan',
                            visualDensity: VisualDensity.compact,
                            onPressed: sedangDiproses
                                ? null
                                : () => _hapusSaran(data),
                            icon: Icon(
                              Icons.delete_outline,
                              color: Colors.red.shade700,
                              size: 20,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isi,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        height: 1.6,
                        color: _dark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 12,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _formatTanggal(tanggal),
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const Spacer(),
                        if (isMyMessage)
                          const Icon(
                            Icons.check_circle,
                            size: 14,
                            color: Colors.green,
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
        ],
      ),
    );
  }
}

class _EditSaranDialog extends StatefulWidget {
  final String isiAwal;
  final Color bg;
  final Color dark;
  final Color primary;

  const _EditSaranDialog({
    required this.isiAwal,
    required this.bg,
    required this.dark,
    required this.primary,
  });

  @override
  State<_EditSaranDialog> createState() => _EditSaranDialogState();
}

class _EditSaranDialogState extends State<_EditSaranDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.isiAwal);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _simpan() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.bg,
      title: Text(
        'Edit Saran & Kesan',
        style: GoogleFonts.playfairDisplay(
          color: widget.dark,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 5,
        maxLength: 1000,
        decoration: InputDecoration(
          hintText: 'Ubah pesanmu...',
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: widget.primary),
          onPressed: _simpan,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}