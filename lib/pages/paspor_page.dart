import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../blockchain_service.dart';
import '../models.dart';
import '../auth_service.dart';
import '../level_service.dart';

const Color primaryColor = Color(0xFFC47959);
const Color bgColor = Color(0xFFFAF2EA);
const Color darkBrown = Color(0xFF3B2418);
const Color cardBrown = Color(0xFF4A2E1B);
const Color goldColor = Color(0xFFE3C28F);

class PasporPage extends StatefulWidget {
  const PasporPage({super.key});

  @override
  State<PasporPage> createState() => _PasporPageState();
}

class _PasporPageState extends State<PasporPage> {
  static const int _perHalaman = 10;

  List<PasporBlock> _chain = [];
  bool _valid = true;

  final TextEditingController _kodeCtrl = TextEditingController();
  bool _sedangCek = false;
  bool _kodeOk = false;
  String? _hasilCek;

  @override
  void dispose() {
    _kodeCtrl.dispose();
    super.dispose();
  }

  int _halaman = 0; 
  bool _halamanAwalSet = false;

  int get _totalHalaman => (_chain.length ~/ _perHalaman) + 1;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    final user = await AuthService.currentUser();
    final uid = user?['id']?.toString(); 
    if (uid == null) return;

    final c = await BlockchainService.getChain(uid);

    if (!mounted) return;

    setState(() {
      _chain = c;
      _valid = BlockchainService.verifyChain(c);

      if (!_halamanAwalSet) {
        _halaman = _chain.length ~/ _perHalaman;
        _halamanAwalSet = true;
      }

      if (_halaman > _totalHalaman - 1) {
        _halaman = _totalHalaman - 1;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final int jumlahStempel = _chain.length;
    final int halamanPenuh = jumlahStempel ~/ _perHalaman;

    final String level = LevelService.getLevelName(jumlahStempel);
    final int? stempelBerikutnya =
        LevelService.stempelLevelBerikutnya(jumlahStempel);
    final String? levelBerikutnya =
        LevelService.namaLevelBerikutnya(jumlahStempel);

    final String infoLevel = stempelBerikutnya == null
        ? '$jumlahStempel stempel • Level tertinggi'
        : '$jumlahStempel stempel • ${stempelBerikutnya - jumlahStempel} lagi ke $levelBerikutnya';

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: RefreshIndicator(
          color: primaryColor,
          onRefresh: loadData,
          child: ListView(
            padding: const EdgeInsets.all(24),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Text(
                'JEJAK RASA',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  letterSpacing: 2,
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Paspor kulinermu',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: darkBrown,
                ),
              ),
              const SizedBox(height: 20),

              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 32,
                  horizontal: 24,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF5B3A2A),
                      Color(0xFF3B2418),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: goldColor.withOpacity(0.3),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'PASPOR RASA',
                      style: GoogleFonts.poppins(
                        color: goldColor,
                        fontSize: 10,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Yogyakarta',
                      style: GoogleFonts.playfairDisplay(
                        color: goldColor,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: goldColor,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.location_city,
                        color: goldColor,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: 80,
                      height: 2,
                      color: goldColor.withOpacity(0.5),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    _buildStat('$jumlahStempel', 'Stempel'),
                    Container(
                      width: 1,
                      height: 30,
                      color: Colors.grey.shade300,
                    ),
                    _buildStat('$halamanPenuh', 'Halaman penuh'),
                    Container(
                      width: 1,
                      height: 30,
                      color: Colors.grey.shade300,
                    ),
                    _buildStat('1', 'Wilayah'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: goldColor),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.workspace_premium,
                      color: primaryColor,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Level Paspor',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                          Text(
                            level,
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: darkBrown,
                            ),
                          ),
                          Text(
                            infoLevel,
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              color: primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Koleksi stempel',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: darkBrown,
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: darkBrown.withOpacity(0.3),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                    ),
                    onPressed: () {
                      final v = BlockchainService.verifyChain(_chain);

                      setState(() => _valid = v);

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            v
                                ? 'Semua stempel asli ✔ Tidak ada yang diubah.'
                                : 'Ada stempel yang diubah atau tidak cocok ✖',
                          ),
                        ),
                      );
                    },
                    child: Text(
                      'Cek keaslian stempel',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: darkBrown,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFEBD7C2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search, size: 18, color: primaryColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _kodeCtrl,
                        textCapitalization: TextCapitalization.characters,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _cariKode(),
                        onChanged: (_) {
                          if (_hasilCek != null) {
                            setState(() => _hasilCek = null);
                          }
                        },
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: darkBrown,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          hintText: 'Cari kode bukti kunjungan',
                          hintStyle: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _sedangCek ? null : _cariKode,
                      child: Text(
                        _sedangCek ? 'Mengecek...' : 'Cek',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_hasilCek != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _kodeOk
                        ? Colors.green.shade50
                        : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _hasilCek!,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      height: 1.5,
                      color: _kodeOk
                          ? Colors.green.shade800
                          : Colors.red.shade800,
                    ),
                  ),
                ),
              const SizedBox(height: 12),

              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _perHalaman,
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1,
                ),
                itemBuilder: (_, i) {
                  final idx = _halaman * _perHalaman + i;
                  if (idx < _chain.length) {
                    return _buildStempelTerisi(_chain[idx]);
                  }
                  return _buildStempelTerkunci(idx);
                },
              ),
              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: _halaman > 0
                        ? () => setState(() => _halaman--)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                    color: darkBrown,
                  ),
                  Text(
                    'Halaman ${_halaman + 1} dari $_totalHalaman',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: darkBrown,
                    ),
                  ),
                  IconButton(
                    onPressed: _halaman < _totalHalaman - 1
                        ? () => setState(() => _halaman++)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                    color: darkBrown,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStat(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: darkBrown,
            ),
          ),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStempelTerisi(PasporBlock b) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _tampilkanKodeStempel(b),
      child: _gambarStempel(b),
    );
  }

  String _formatTanggal(DateTime t) => '${t.day} ${_bulan(t.month)} ${t.year}';

  void _tampilkanKodeStempel(PasporBlock b) {
    final kode = BlockchainService.kodeBukti(b);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          b.namaWarung,
          style: GoogleFonts.playfairDisplay(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: darkBrown,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Check-in: ${_formatTanggal(b.timestamp)}',
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 14),
            Text(
              'Kode bukti kunjungan',
              style: GoogleFonts.poppins(fontSize: 11, color: darkBrown),
            ),
            const SizedBox(height: 4),
            SelectableText(
              kode,
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tunjukkan kode ini ke temanmu. Mereka bisa mengeceknya lewat '
              'kolom cari kode di halaman Paspor.',
              style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: kode));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Kode disalin')),
              );
            },
            child: const Text('Salin'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _cariKode() async {
    final kode = _kodeCtrl.text.trim();
    if (kode.isEmpty) {
      setState(() {
        _kodeOk = false;
        _hasilCek = 'Isi kodenya dulu.';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _sedangCek = true;
      _hasilCek = null;
    });
    try {
      final r = await BlockchainService.cekKode(kode);
      if (!mounted) return;
      setState(() {
        _sedangCek = false;
        if (r == null) {
          _kodeOk = false;
          _hasilCek = 'Kode tidak ditemukan. Kode ini tidak ada di rantai.';
        } else {
          _kodeOk = true;
          final t = DateTime.tryParse((r['created_at'] ?? '').toString());
          final nama = (r['nama'] ?? '').toString().trim();
          _hasilCek = 'Kode valid ✔\n'
              '${nama.isEmpty ? 'Seorang pengguna' : nama} mengunjungi '
              '${r['nama_warung']}'
              '${t != null ? '\npada ${_formatTanggal(t)}' : ''}';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sedangCek = false;
        _kodeOk = false;
        _hasilCek = 'Tidak dapat terhubung ke server.';
      });
    }
  }

  Widget _gambarStempel(PasporBlock b) {
    return LayoutBuilder(
      builder: (context, c) {
        final d = c.maxWidth;
        final badge = (d * 0.24).clamp(16.0, 40.0);

        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF7E8D6),
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFFEBD7C2),
              width: 1,
            ),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: d * 0.66,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: badge,
                      height: badge,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: darkBrown,
                          width: 1.2,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          b.namaWarung.isNotEmpty ? b.namaWarung[0] : '?',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: badge * 0.5,
                            fontWeight: FontWeight.bold,
                            color: darkBrown,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: d * 0.04),
                    Text(
                      b.namaWarung,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: (d * 0.085).clamp(6.5, 11.0),
                        fontWeight: FontWeight.w600,
                        color: darkBrown,
                      ),
                    ),
                    SizedBox(height: d * 0.02),
                    SizedBox(
                      width: double.infinity, 
                      child: FittedBox(
                        fit: BoxFit.scaleDown, 
                        child: Text(
                          '${b.timestamp.day} ${_bulan(b.timestamp.month)} ${b.timestamp.year}',
                          maxLines: 1, 
                          style: GoogleFonts.poppins(
                            fontSize: (d * 0.068).clamp(6.0, 9.0),
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStempelTerkunci(int index) {
    return LayoutBuilder(
      builder: (context, c) {
        final d = c.maxWidth;
        const warna = Color(0xFFC9B5A5);

        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF7E8D6).withOpacity(0.5),
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFFEBD7C2),
              width: 1,
            ),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: d * 0.66,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: (d * 0.14).clamp(12.0, 24.0),
                      color: warna,
                    ),
                    SizedBox(height: d * 0.04),
                    Text(
                      'Misteri',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: (d * 0.085).clamp(6.5, 11.0),
                        fontWeight: FontWeight.w600,
                        color: warna,
                      ),
                    ),
                    SizedBox(height: d * 0.02),
                    Text(
                      'Terkunci',
                      style: GoogleFonts.poppins(
                        fontSize: (d * 0.068).clamp(6.0, 9.0),
                        color: warna,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _bulan(int m) => const [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'Mei',
        'Jun',
        'Jul',
        'Agu',
        'Sep',
        'Okt',
        'Nov',
        'Des',
      ][m - 1];
}