import '../widgets/bottom_nav.dart';
import '../widgets/warung_image.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data_service.dart';
import '../models.dart';
import '../currency_service.dart';
import '../time_service.dart';
import '../widgets/warung_card.dart';
import '../blockchain_service.dart';
import '../auth_service.dart';
import 'compass_page.dart';
import 'asisten_page.dart';
import '../level_service.dart';
import '../notification_service.dart';
import '../notification_events.dart';
import 'package:sensors_plus/sensors_plus.dart';

const Color primaryColor = Color(0xFFC47959);
const Color bgColor = Color(0xFFFAF2EA);
const Color darkBrown = Color(0xFF3B2418);

class JelajahPage extends StatefulWidget {
  const JelajahPage({super.key});
  @override
  State<JelajahPage> createState() => _JelajahPageState();
}

class _JelajahPageState extends State<JelajahPage> {
  List<Warung> _all = [];
  List<Warung> _filtered = [];
  LatLng _me = const LatLng(-7.7956, 110.3695);
  String _q = '';
  String _kategori = 'Semua';
  String _mataUang = 'IDR';
  String _zonaWaktu = 'Asia/Jakarta';
  String _zonaLabel = 'WIB';

  String? _prefMata;
  String? _prefZona;
  bool _useMockLocation = false;
  String _lokasiNama = 'Mencari lokasi...';

  String _namaUser = '';
  String _fotoStr = '';
  Uint8List? _fotoProfil;
  Timer? _userTimer;

  static const double _radiusCheckIn = 100;
  Set<int> _sudahCheckin = {};

  final TextEditingController _hargaController =
      TextEditingController(text: '35.000');
  final TextEditingController _jamController =
      TextEditingController(text: '07:00 - 21:00');

  StreamSubscription<AccelerometerEvent>? _shakeSub;
  DateTime _lastShake = DateTime.fromMillisecondsSinceEpoch(0);
  int _shakeHits = 0;
  DateTime _firstHit = DateTime.fromMillisecondsSinceEpoch(0);

  StreamSubscription<Position>? _posSub;
  bool _pengingatAktif = true;
  final Set<String> _sudahDiingatkan = {};

  static const double _radiusNotif = 300;

  static const double _jarakDemo = 35;

  bool _lokasiSiap = false;

  @override
  void initState() {
    super.initState();
    _load();
    _initLoc();
    _muatUser();
    _muatSudahCheckin();
    _muatPreferensi();

    notifikasiDiketuk.addListener(_tanganiNotifTap);

    _shakeSub = accelerometerEventStream(
        samplingPeriod: SensorInterval.gameInterval)
    .listen((e) {
    final total = sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    debugPrint('[Shake] total=$total'); 
    if (total < 22) return;

    final now = DateTime.now();
    if (now.difference(_firstHit).inMilliseconds > 800) {
      _firstHit = now;
      _shakeHits = 0;
    }
    _shakeHits++;
    if (_shakeHits < 2) return;

    final tabJelajahAktif = (mainShellKey.currentState?.indexAktif ?? 0) == 0;
    if (now.difference(_lastShake).inMilliseconds > 2000 &&
        mounted &&
        tabJelajahAktif &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      _lastShake = now;
      _shakeHits = 0;
      HapticFeedback.mediumImpact();
      _bingungMakanApa();
    }
  }, onError: (e) {
    debugPrint('Sensor goyang error: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Sensor goyang tidak tersedia di perangkat ini.')));
    }
  });

    _userTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) {
        _muatUser();
        _muatPreferensi();
      },
    );
  }

  @override
  void dispose() {
    notifikasiDiketuk.removeListener(_tanganiNotifTap);
    _shakeSub?.cancel();
    _posSub?.cancel();
    _userTimer?.cancel();
    _hargaController.dispose();
    _jamController.dispose();
    super.dispose();
  }

  Future<void> _muatPreferensi() async {
    final prefs = await SharedPreferences.getInstance();
    _pengingatAktif = prefs.getBool('pengingat_sekitar') ?? true;
    final mata = prefs.getString('profile_mata_uang') ?? 'IDR';
    final zona = prefs.getString('profile_zona_waktu') ?? 'WIB';

    if (mata == _prefMata && zona == _prefZona) return;
    _prefMata = mata;
    _prefZona = zona;

    const zonaMap = {
      'WIB': 'Asia/Jakarta',
      'WITA': 'Asia/Makassar',
      'WIT': 'Asia/Jayapura',
      'London': 'Europe/London',
    };

    if (!mounted) return;
    setState(() {
      if (['IDR', 'USD', 'EUR', 'GBP'].contains(mata)) _mataUang = mata;
      if (zonaMap.containsKey(zona)) {
        _zonaLabel = zona;
        _zonaWaktu = zonaMap[zona]!;
      }
    });
  }

  Future<void> _muatUser() async {
    final user = await AuthService.currentUser();
    if (!mounted || user == null) return;

    final nama = (user['nama'] ?? '').toString();
    final fotoStr = (user['foto'] ?? '').toString();

    if (nama == _namaUser && fotoStr == _fotoStr) return;

    Uint8List? foto;
    if (fotoStr.isNotEmpty) {
      try {
        foto = base64Decode(fotoStr);
      } catch (_) {
        foto = null;
      }
    }

    setState(() {
      _namaUser = nama;
      _fotoStr = fotoStr;
      _fotoProfil = foto;
    });
  }

  String _inisial(String nama) {
    final parts = nama.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  Future<void> _load() async {
    final list = await DataService.loadWarung();
    _all = list;
    _filtered = list;
    try {
      await CurrencyService.getRates();
    } catch (_) {}
    if (!mounted) return;
    setState(() {});
    _cekPengingat();
    _tanganiNotifTap(); 
  }

  void _tanganiNotifTap() {
    final tujuan = notifikasiDiketuk.value;
    if (tujuan == null || !mounted) return;

    final butuhData = tujuan.startsWith('warung:') || tujuan == 'acak';
    if (butuhData && _all.isEmpty) return;

    notifikasiDiketuk.value = null;

    Navigator.of(context).popUntil((r) => r.isFirst);

    if (tujuan == 'saran') {
      mainShellKey.currentState?.pindahTab(5);
    } else if (tujuan == 'paspor') {
      mainShellKey.currentState?.pindahTab(4);
    } else {
      mainShellKey.currentState?.pindahTab(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (tujuan == 'acak') {
          _bingungMakanApa();
        } else if (tujuan.startsWith('warung:')) {
          final id =  int.tryParse(tujuan.substring(7));
          final cocok = _all.where((x) => x.id == id);
          if (cocok.isNotEmpty) {
            _showBottomSheetDetail(cocok.first, 'Pengingat',
                jadwalkanPengingat: false);
          }
        }
      });
    }
  }

  Future<void> _initLoc() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          setState(() => _lokasiNama = 'GPS mati');
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Nyalakan GPS agar pengingat sekitar bekerja.')));
        }
        return;
      }

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() => _lokasiNama = 'Izin lokasi ditolak');
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  'Izin lokasi ditolak. Aktifkan lewat Setelan HP > Aplikasi > Rasa Jogja > Izin.')));
        }
        return;
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
            timeLimit: const Duration(seconds: 15));
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      _posSub?.cancel();
      _posSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, distanceFilter: 50),
      ).listen((p) {
        if (!mounted) return;
        final pertama = !_lokasiSiap;
        _lokasiSiap = true;
        setState(() => _me = LatLng(p.latitude, p.longitude));
        _cekPengingat();
        if (pertama) _updateNamaLokasi(p.latitude, p.longitude);
      });

      if (pos == null) {
        if (mounted) setState(() => _lokasiNama = 'Lokasi tidak tersedia');
        return;
      }
      if (!mounted) return;

      final akhir = pos;
      _lokasiSiap = true;
      setState(() => _me = LatLng(akhir.latitude, akhir.longitude));

      _cekPengingat();
      _updateNamaLokasi(akhir.latitude, akhir.longitude);
    } catch (e) {
      debugPrint('[Lokasi] gagal: $e');
      if (mounted) setState(() => _lokasiNama = 'Lokasi tidak tersedia');
    }
  }

  Future<void> _updateNamaLokasi(double lat, double lng) async {
    try {
      final uri = Uri.parse(
          'https://nominatim.openstreetmap.org/reverse'
          '?format=jsonv2&lat=$lat&lon=$lng&zoom=16&accept-language=id');

      final response = await http
          .get(
            uri,
            headers:
                kIsWeb ? null : {'User-Agent': 'RasaJogja/1.0 (tugas kuliah)'},
          )
          .timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final a = (data['address'] ?? {}) as Map<String, dynamic>;

      final bagian = a['suburb'] ??
          a['village'] ??
          a['neighbourhood'] ??
          a['city_district'] ??
          a['quarter'];
      final kota = a['city'] ??
          a['town'] ??
          a['county'] ??
          a['regency'] ??
          a['state'];

      final nama = [bagian, kota]
          .where((e) => e != null && e.toString().isNotEmpty)
          .join(', ');

      if (!mounted) return;
      setState(() => _lokasiNama = nama.isNotEmpty ? nama : 'Lokasi saat ini');
    } catch (_) {
      if (mounted) setState(() => _lokasiNama = 'Lokasi saat ini');
    }
  }

  List<int>? _parseJam(String s) {
    final m = RegExp(r'(\d{1,2})[:.](\d{2})\s*-\s*(\d{1,2})[:.](\d{2})')
        .firstMatch(s);
    if (m == null) return null;
    final buka = int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
    final tutup = int.parse(m.group(3)!) * 60 + int.parse(m.group(4)!);
    return [buka, tutup];
  }

  Future<void> _cekPengingat() async {
    if (!_pengingatAktif || _all.isEmpty) {
      debugPrint(
          '[Pengingat] dilewati: aktif=$_pengingatAktif, jumlahWarung=${_all.length}');
      return;
    }

    if (!_lokasiSiap && !_useMockLocation) {
      debugPrint('[Pengingat] dilewati: lokasi GPS belum siap');
      return;
    }

    final wib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final menitSekarang = wib.hour * 60 + wib.minute;
    final hari = '${wib.year}-${wib.month}-${wib.day}';

    Warung? terdekat;
    double jarakMin = double.infinity;
    int? sisaMenit;
    for (final x in _all) {
      final j = _jarakKe(x);
      if (j >= jarakMin) continue;

      var buka = true;
      int? sisa;
      final jam = _parseJam(x.jamBuka);
      if (jam != null) {
        final jBuka = jam[0], jTutup = jam[1];
        if (jTutup > jBuka) {
          buka = menitSekarang >= jBuka && menitSekarang < jTutup;
          sisa = jTutup - menitSekarang;
        } else {
          buka = menitSekarang >= jBuka || menitSekarang < jTutup;
          sisa = (jTutup - menitSekarang + 1440) % 1440;
        }
      }
      if (!buka) continue;

      jarakMin = j;
      terdekat = x;
      sisaMenit = sisa;
    }

    if (terdekat == null) {
      debugPrint(
          '[Pengingat] tidak ada warung yang sedang buka (jamWIB=${wib.hour}:${wib.minute})');
      return;
    }
    final w = terdekat;

    debugPrint(
        '[Pengingat] terdekat(buka)=${w.nama}, jarak=${jarakMin.round()} m, jam=${w.jamBuka}, jamWIB=${wib.hour}:${wib.minute}, mock=$_useMockLocation, radius=$_radiusNotif');

    if (jarakMin <= 2000 &&
        sisaMenit != null &&
        sisaMenit <= 60 &&
        _sudahDiingatkan.add('tutup_${w.id}_$hari')) {
      await NotificationService.showNotification(
        id: 2000 + w.id,
        payload: 'warung:${w.id}',
        title: '${w.nama} segera tutup',
        body:
            'Tinggal ±$sisaMenit menit lagi. Jaraknya ${_formatJarak(jarakMin)} dari kamu.',
      );
      return;
    }

    if (jarakMin <= _radiusNotif &&
        _sudahDiingatkan.add('dekat_${w.id}_$hari')) {
      await NotificationService.showNotification(
        id: 1000 + w.id,
        payload: 'warung:${w.id}',
        title: 'Kamu dekat ${w.nama}',
        body:
            '${w.kulinerUtama} • ⭐ ${w.rating.toStringAsFixed(1)} • ${_formatJarak(jarakMin)} dari sini.',
      );
    } else {
      debugPrint(
          '[Pengingat] tidak kirim: jarak ${jarakMin.round()} m (radius $_radiusNotif) atau sudah diingatkan hari ini');
    }
  }

  Future<void> _togglePengingat(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    if (v) {
      final ok = await NotificationService.requestNotificationPermission();
      if (!ok) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  'Izin notifikasi ditolak. Aktifkan lewat pengaturan HP.')));
        }
        return;
      }
    }
    await prefs.setBool('pengingat_sekitar', v);
    if (!mounted) return;
    setState(() => _pengingatAktif = v);
    if (v) {
      _sudahDiingatkan.clear();
      await NotificationService.showNotification(
        id: 1,
        title: 'Pengingat sekitar aktif',
        body: 'Kamu akan diberi tahu saat dekat warung atau warung mau tutup.',
      );
      _cekPengingat();
    }
  }

  void _apply() {
    setState(() => _filtered =
        DataService.cari(_all, _q, kategori: _kategori));
  }

  double _jarakKe(Warung w) => _useMockLocation
      ? _jarakDemo
      : DataService.jarakMeter(_me.latitude, _me.longitude, w.lat, w.lng);

  bool _bisaCheckIn(Warung w) =>
      !_sudahCheckin.contains(w.id) && _jarakKe(w) <= _radiusCheckIn;

  String _labelCheckIn(Warung w) {
    if (_sudahCheckin.contains(w.id)) return 'Sudah';
    if (_jarakKe(w) > _radiusCheckIn) return 'Tidak tersedia';
    return 'Check-in';
  }

  String _infoCheckIn(Warung w) {
    if (_sudahCheckin.contains(w.id)) {
      return 'Kamu sudah check-in di warung ini.';
    }
    if (_jarakKe(w) > _radiusCheckIn) {
      return 'Dekati warung hingga maks. ${_radiusCheckIn.toStringAsFixed(0)} m untuk check-in.';
    }
    return 'Klik tombol Check-in untuk menyimpan stempel.';
  }

  String _formatJarak(double m) => m < 1000
      ? '${m.toStringAsFixed(0)} m'
      : '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  Widget _tombolCheckInDetail(Warung w) {
    final sudah = _sudahCheckin.contains(w.id);
    final jarak = _jarakKe(w);
    final dekat = jarak <= _radiusCheckIn;

    final label = sudah
        ? 'Sudah Check-in'
        : (dekat
            ? 'Check-in di Sini'
            : 'Tidak tersedia • ${jarak.toStringAsFixed(0)} m dari warung');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Text(
            'Jarak dari lokasimu: ${_formatJarak(jarak)}'
            '${_useMockLocation ? ' (mode demo)' : ''}',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[700]),
          ),
        ),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: darkBrown,
                disabledBackgroundColor: Colors.grey.shade400,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25))),
            onPressed: (sudah || !dekat) ? null : () => _prosesCheckIn(w),
            child: Text(label,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  Future<void> _muatSudahCheckin() async {
    final user = await AuthService.currentUser();
    final uid = user?['id']?.toString();
    if (uid == null) return;

    try {
      final chain = await BlockchainService.getChain(uid);
      if (!mounted) return;
      setState(() => _sudahCheckin = chain.map((b) => b.locationId).toSet());
    } catch (_) {}
  }

    Future<void> _prosesCheckIn(Warung w) async {
    final jarak = _jarakKe(w);
    if (jarak > _radiusCheckIn) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Kamu harus berada dalam ${_radiusCheckIn.toStringAsFixed(0)} m dari ${w.nama}.')));
      return;
    }

    final user = await AuthService.currentUser();
    final uid = user?['id']?.toString();
    if (uid == null) return;

    final chainSebelum = await BlockchainService.getChain(uid);
    if (chainSebelum.any((b) => b.locationId == w.id)) {
      if (!mounted) return;
      setState(() => _sudahCheckin = chainSebelum.map((b) => b.locationId).toSet());
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Kamu sudah check-in di ${w.nama}.')));
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );

    final String? errorPesan = await BlockchainService.addBlock(uid, w.id, w.nama);

    if (!mounted) return;
    Navigator.pop(context); 

    if (errorPesan != null) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Check-in Gagal!'),
          content: Text('Error: $errorPesan'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
      return;
    }

    final chain = await BlockchainService.getChain(uid);
    if (mounted) setState(() => _sudahCheckin = chain.map((b) => b.locationId).toSet());
    
    await NotificationService.showNotification(
      payload: 'paspor',
      title: 'Check-in Berhasil!',
      body: 'Stempel baru dari ${w.nama} sudah masuk ke paspormu.',
    );
    await LevelService.checkLevel(chain.length);

    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text('Check-in Berhasil!',
                  style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold)),
              content: Text(
                  'Stempel dari ${w.nama} sudah masuk ke paspormu.',
                  style: GoogleFonts.poppins(fontSize: 13)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Lanjut Jelajah',
                      style: GoogleFonts.poppins(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primaryColor),
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).popUntil((route) => route is! PopupRoute);
                    if (mainShellKey.currentState != null) {
                      mainShellKey.currentState!.pindahTab(4);
                    }
                  },
                  child: Text('Lihat Paspor',
                      style: GoogleFonts.poppins(color: Colors.white)),
                ),
              ],
            ));
  }

  void _bingungMakanApa() {
    final sumber = _all.isNotEmpty ? _all : _filtered;
    if (sumber.isEmpty) return;
    final randomWarung = sumber[Random().nextInt(sumber.length)];
    _showBottomSheetDetail(randomWarung, "Rekomendasi Acak");
  }

  void _bukaKompas(Warung w) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => CompassPage(targetWarung: w)));
  }

  void _bukaAsistenRasa() {
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => const AsistenPage()));
  }

  void _bukaSemuaWarung(List<Warung> semuaWarung) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: const BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Daftar Warung',
                      style: GoogleFonts.playfairDisplay(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: darkBrown),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: darkBrown),
                      onPressed: () => Navigator.pop(context),
                    )
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: semuaWarung.length,
                  itemBuilder: (context, i) {
                    final w = semuaWarung[i];
                    final jarak = DataService.jarakMeter(
                        _me.latitude, _me.longitude, w.lat, w.lng);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () =>
                                _showBottomSheetDetail(w, "Detail Warung"),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(

                                color: Colors.white,
                                // color: (i % 2 == 0) ? Colors.white : Colors.red,

                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.04),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: WarungImage(
                                      w.urlFoto,
                                      width: 100,
                                      height: 100,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color:
                                                primaryColor.withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            w.kulinerUtama,
                                            style: GoogleFonts.poppins(
                                                fontSize: 10,
                                                color: primaryColor,
                                                fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          w.nama,
                                          style: GoogleFonts.playfairDisplay(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: darkBrown),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text(
                                              '${jarak.toStringAsFixed(1)} m',
                                              style: GoogleFonts.poppins(
                                                  fontSize: 11,
                                                  color: Colors.grey),
                                            ),
                                            if (w.rating > 0) ...[
                                              const SizedBox(width: 10),
                                              const Icon(Icons.star_rounded,
                                                  size: 15,
                                                  color: Color(0xFFF5A623)),
                                              const SizedBox(width: 2),
                                              Text(
                                                w.rating.toStringAsFixed(1),
                                                style: GoogleFonts.poppins(
                                                    fontSize: 11,
                                                    fontWeight:
                                                        FontWeight.bold,
                                                    color: darkBrown),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Rp ${w.hargaMin} - ${w.hargaMax}',
                                          style: GoogleFonts.poppins(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: darkBrown),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _bukaPetaPenuh(List<Warung> warungs) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: SizedBox(
            height: 500,
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(initialCenter: _me, initialZoom: 14),
                  children: [
                    TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.rasa_jogja'),
                    MarkerLayer(markers: [
                      Marker(
                          point: _me,
                          width: 40,
                          height: 40,
                          child: const Icon(Icons.my_location,
                              color: Colors.blue, size: 24)),
                      for (final w in warungs)
                        Marker(
                            key: ValueKey(w.id),
                            point: LatLng(w.lat, w.lng),
                            width: 40,
                            height: 40,
                            child: GestureDetector(
                              onTap: () {
                                _showBottomSheetDetail(w, "Detail Warung");
                              },
                              child: const Icon(Icons.location_on,
                                  color: darkBrown, size: 36),
                            )),
                    ]),
                  ],
                ),
                Positioned(
                    top: 10,
                    right: 10,
                    child: CircleAvatar(
                        backgroundColor: Colors.white,
                        child: IconButton(
                            icon: const Icon(Icons.close, color: Colors.black),
                            onPressed: () => Navigator.pop(context)))),
              ],
            ),
          ),
        );
      },
    );
  }

  static const Duration _jedaPengingatDetail = Duration(minutes: 5);

  bool _bukaPada(Warung w, DateTime wib) {
    final jam = _parseJam(w.jamBuka);
    if (jam == null) return true;
    final m = wib.hour * 60 + wib.minute;
    final buka = jam[0], tutup = jam[1];
    return tutup > buka ? (m >= buka && m < tutup) : (m >= buka || m < tutup);
  }

  void _jadwalkanPengingatDetail(Warung w) {
    final nanti = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 7))
        .add(_jedaPengingatDetail);
    if (!_bukaPada(w, nanti)) {
      debugPrint('Reminder dilewati: ${w.nama} sudah tutup pada $nanti WIB');
      return;
    }

    NotificationService.jadwalkan(
      id: NotificationService.idPengingatDetail,
      payload: 'warung:${w.id}',
      title: 'Masih kepikiran ${w.nama}?',
      body:
          '⭐ ${w.rating.toStringAsFixed(1)} • Buka ${w.jamBuka} WIB. Yuk mampir sekarang!',
      delay: _jedaPengingatDetail,
    );
  }

  void _showBottomSheetDetail(Warung w, String judul,
      {bool jadwalkanPengingat = true}) {
    if (jadwalkanPengingat) _jadwalkanPengingatDetail(w);
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.75,
            decoration: const BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(28)),
                        child: WarungImage(w.urlFoto,
                            height: 200, width: double.infinity),
                      ),
                      Positioned(
                          top: 16,
                          right: 16,
                          child: CircleAvatar(
                              backgroundColor: Colors.white,
                              child: IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () => Navigator.pop(context)))),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(judul,
                            style: GoogleFonts.poppins(
                                color: primaryColor,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5)),
                        const SizedBox(height: 4),
                        Text(w.nama,
                            style: GoogleFonts.playfairDisplay(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: darkBrown)),
                        if (w.rating > 0) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              for (int s = 1; s <= 5; s++)
                                Icon(
                                  w.rating >= s
                                      ? Icons.star_rounded
                                      : (w.rating >= s - 0.5
                                          ? Icons.star_half_rounded
                                          : Icons.star_outline_rounded),
                                  size: 20,
                                  color: const Color(0xFFF5A623),
                                ),
                              const SizedBox(width: 6),
                              Text(w.rating.toStringAsFixed(1),
                                  style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: darkBrown)),
                            ],
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(w.deskripsi,
                            style:
                                GoogleFonts.poppins(fontSize: 13, height: 1.5)),
                        const SizedBox(height: 20),
                        _buildInfoRow(Icons.location_on, w.alamat),
                        const SizedBox(height: 8),
                        _buildInfoRow(
                            Icons.schedule, "Buka: ${w.jamBuka} (WIB)"),
                        const SizedBox(height: 8),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                  color: darkBrown, width: 1.5),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25)),
                            ),
                            icon:
                                const Icon(Icons.directions, color: darkBrown),
                            label: Text('Buka Rute',
                                style: GoogleFonts.poppins(
                                    color: darkBrown,
                                    fontWeight: FontWeight.bold)),
                            onPressed: () async {
                              final url = Uri.parse(
                                  'https://www.google.com/maps/dir/?api=1&destination=${w.lat},${w.lng}');

                              if (!await launchUrl(url,
                                  mode: LaunchMode.externalApplication)) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content:
                                            Text('Gagal membuka Google Maps.')),
                                  );
                                }
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        _tombolCheckInDetail(w)
                      ],
                    ),
                  )
                ],
              ),
            ),
          );
        });
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey),
        const SizedBox(width: 8),
        Expanded(
            child: Text(text,
                style: GoogleFonts.poppins(
                    fontSize: 13, color: Colors.grey.shade700))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final dekat = List<Warung>.from(_filtered)
      ..sort((a, b) =>
          DataService.jarakMeter(_me.latitude, _me.longitude, a.lat, a.lng)
              .compareTo(DataService.jarakMeter(
                  _me.latitude, _me.longitude, b.lat, b.lng)));
    final top3 = dekat.take(5).toList();
    final terdekat = top3.isNotEmpty ? top3.first : null;
    final jarakAsli = terdekat != null
        ? DataService.jarakMeter(
            _me.latitude, _me.longitude, terdekat.lat, terdekat.lng)
        : 9999.0;
    final jarakTerdekat = _useMockLocation ? _jarakDemo : jarakAsli;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Row(
                children: [
                  const Icon(Icons.location_on, size: 20, color: primaryColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(_lokasiNama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                            fontSize: 13, fontWeight: FontWeight.w500)),
                  ),
                  GestureDetector(
                    onLongPress: () {
                      setState(() => _useMockLocation = !_useMockLocation);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(_useMockLocation
                              ? 'Mode demo lokasi aktif'
                              : 'Mode demo lokasi mati')));
                      if (_useMockLocation) _cekPengingat();
                    },
                    child: IconButton(
                      icon: Icon(Icons.my_location,
                          color:
                              _useMockLocation ? Colors.green : Colors.grey),
                      onPressed: () async {
                        setState(() => _lokasiNama = 'Mencari lokasi...');
                        await _initLoc();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Lokasi diperbarui.')));
                      },
                    ),
                  ),
                  GestureDetector(
                    onTap: () => mainShellKey.currentState?.pindahTab(6),
                    child: CircleAvatar(
                      backgroundColor: primaryColor,
                      radius: 18,
                      backgroundImage: _fotoProfil != null
                          ? MemoryImage(_fotoProfil!)
                          : null,
                      child: _fotoProfil == null
                          ? Text(_inisial(_namaUser),
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 13))
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                height: 220,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  image: const DecorationImage(
                      image: AssetImage('assets/malioboro.jpg'),
                      fit: BoxFit.cover),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.8)
                        ]),
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text('RASA YANG PUNYA CERITA',
                          style: GoogleFonts.poppins(
                              color: Colors.white70,
                              fontSize: 10,
                              letterSpacing: 2)),
                      const SizedBox(height: 8),
                      Text('Jelajah rasa,\ntemukan Jogja.',
                          style: GoogleFonts.playfairDisplay(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              height: 1.05)),
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => _bukaSemuaWarung(_filtered),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                              color: primaryColor,
                              borderRadius: BorderRadius.circular(20)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Mulai jelajah',
                                  style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(width: 6),
                              const Icon(Icons.arrow_forward,
                                  color: Colors.white, size: 14),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Cari gudeg, bakpia, atau warung...',
                  hintStyle:
                      GoogleFonts.poppins(fontSize: 13, color: Colors.grey),
                  prefixIcon: const Icon(Icons.search, color: Colors.grey),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onChanged: (v) {
                  _q = v;
                  _apply();
                },
              ),
            ),
            const SizedBox(height: 12),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  for (final k in [
                    'Semua',
                    'Makanan',
                    'Jajanan',
                    'Minuman',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(k,
                            style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: _kategori == k
                                    ? Colors.white
                                    : darkBrown)),
                        selected: _kategori == k,
                        selectedColor: primaryColor,
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: Colors.grey.shade300)),
                        onSelected: (v) {
                          _kategori = k;
                          _apply();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Pilihan di dekatmu',
                      style: GoogleFonts.playfairDisplay(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: darkBrown)),
                  GestureDetector(
                    onTap: () => _bukaSemuaWarung(_filtered),
                    child: Text('Lihat semua →',
                        style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: primaryColor,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < top3.length; i++) ...[
                    if (i > 0) const SizedBox(width: 16),
                    WarungCard(
                      warung: top3[i],
                      me: _me,
                      mataUang: _mataUang,
                      onTap: () =>
                          _showBottomSheetDetail(top3[i], "Detail Warung"),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20)),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                  color: bgColor,
                                  borderRadius: BorderRadius.circular(12)),
                              child:
                                  const Icon(Icons.map, color: primaryColor)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('PETA RASA JOGJA',
                                    style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        letterSpacing: 1,
                                        color: primaryColor,
                                        fontWeight: FontWeight.bold)),
                                Text('${_filtered.length} warung menantimu',
                                    style: GoogleFonts.playfairDisplay(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold)),
                                Text('Temukan kuliner autentik di sekitarmu.',
                                    style: GoogleFonts.poppins(
                                        fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                          ),
                          CircleAvatar(
                            backgroundColor: darkBrown,
                            child: IconButton(
                                icon: const Icon(Icons.arrow_forward,
                                    color: Colors.white, size: 18),
                                onPressed: () => _bukaPetaPenuh(_filtered)),
                          ),
                        ],
                      ),
                    ),
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(20)),
                      child: SizedBox(
                        height: 150,
                        child: FlutterMap(
                          options: MapOptions(
                              initialCenter: _me,
                              initialZoom: 13,
                              interactionOptions: const InteractionOptions(
                                  flags: InteractiveFlag.none)),
                          children: [
                            TileLayer(
                                urlTemplate:
                                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'com.example.rasa_jogja'),
                            MarkerLayer(markers: [
                              Marker(
                                  point: _me,
                                  width: 40,
                                  height: 40,
                                  child: const Icon(Icons.my_location,
                                      color: Colors.orange, size: 24)),
                              for (final w in top3)
                                Marker(
                                    key: ValueKey(w.id),
                                    point: LatLng(w.lat, w.lng),
                                    width: 40,
                                    height: 40,
                                    child: GestureDetector(
                                      onTap: () => _showBottomSheetDetail(
                                          w, "Detail Warung"),
                                      child: const Icon(Icons.location_on,
                                          color: darkBrown, size: 30),
                                    )),
                            ]),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            if (terdekat != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    children: [
                      Icon(Icons.location_on,
                          color: darkBrown,
                          size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${jarakTerdekat.toStringAsFixed(0)} METER',
                                style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: darkBrown)),
                            Text(terdekat.nama,
                                style: GoogleFonts.poppins(
                                    fontSize: 14, fontWeight: FontWeight.bold)),
                            Text(
                                _infoCheckIn(terdekat),
                                style: GoogleFonts.poppins(
                                    fontSize: 10, color: Colors.grey)),
                          ],
                        ),
                      ),

                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: darkBrown,
                            disabledBackgroundColor: Colors.grey.shade400,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20))),
                        onPressed: _bisaCheckIn(terdekat)
                            ? () => _prosesCheckIn(terdekat)
                            : null,
                        child: Row(
                          children: [
                            Icon(
                                _sudahCheckin.contains(terdekat.id) ||
                                        _bisaCheckIn(terdekat)
                                    ? Icons.check
                                    : Icons.lock_outline,
                                color: Colors.white,
                                size: 16),
                            const SizedBox(width: 4),
                            Text(_labelCheckIn(terdekat),
                                style: GoogleFonts.poppins(
                                    color: Colors.white, 
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 24),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text('Harga & waktu lokal',
                  style: GoogleFonts.playfairDisplay(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: darkBrown)),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                            child: Text('Harga',
                                style: GoogleFonts.poppins(fontSize: 13))),
                        DropdownButton<String>(
                          value: _mataUang,
                          underline: const SizedBox(),
                          style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: darkBrown,
                              fontWeight: FontWeight.bold),
                          items: ['IDR', 'USD', 'EUR', 'GBP']
                              .map((e) =>
                                  DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setState(() => _mataUang = v!),
                        ),
                      ],
                    ),
                    TextField(
                      controller: _hargaController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [_RibuanFormatter()],
                      style: GoogleFonts.playfairDisplay(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: darkBrown),
                      decoration: InputDecoration(
                        prefixText: _mataUang == 'IDR' ? 'Rp ' : '$_mataUang ',
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onChanged: (val) => setState(() {}),
                    ),
                    if (_mataUang != 'IDR')
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(top: 4, bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: primaryColor.withOpacity(0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.swap_horiz,
                                  size: 16, color: primaryColor),
                              const SizedBox(width: 6),
                              Expanded( 
                              child: Text(
                                CurrencyService.formatToIDR(
                                    double.tryParse(_hargaController.text.replaceAll('.', '')) ?? 0, _mataUang),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1, 
                                style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold, color: primaryColor),
                              ),
                            ),
                            ],
                          ),
                        ),
                      ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                            child: Text('Jam buka (WIB)',
                                style: GoogleFonts.poppins(fontSize: 13))),
                        DropdownButton<String>(
                          value: _zonaWaktu,
                          underline: const SizedBox(),
                          style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: darkBrown,
                              fontWeight: FontWeight.bold),
                          items: [
                            {'val': 'Asia/Jakarta', 'label': 'WIB'},
                            {'val': 'Asia/Makassar', 'label': 'WITA'},
                            {'val': 'Asia/Jayapura', 'label': 'WIT'},
                            {'val': 'Europe/London', 'label': 'London'},
                          ]
                              .map((e) => DropdownMenuItem(
                                  value: e['val'], child: Text(e['label']!)))
                              .toList(),
                          onChanged: (v) {
                            setState(() {
                              _zonaWaktu = v!;
                              _zonaLabel = v == 'Asia/Jakarta'
                                  ? 'WIB'
                                  : v == 'Asia/Makassar'
                                      ? 'WITA'
                                      : v == 'Asia/Jayapura'
                                          ? 'WIT'
                                          : 'London';
                            });
                          },
                        ),
                      ],
                    ),
                    TextField(
                      controller: _jamController,
                      style: GoogleFonts.playfairDisplay(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: darkBrown),
                      decoration: const InputDecoration(
                        hintText: 'Format: 07:00 - 21:00',
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
                      ),
                      onChanged: (val) => setState(() {}),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEBD7C2).withOpacity(0.4),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFEBD7C2)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.access_time,
                                size: 16, color: darkBrown),
                            const SizedBox(width: 6),
                            Expanded( 
                            child: Text(
                              'Konversi ke $_zonaLabel: ${TimeService.konversiJamBuka(_jamController.text, _zonaLabel)}',
                              overflow: TextOverflow.ellipsis, 
                              maxLines: 1,
                              style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: darkBrown),
                            ),
                          ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: _bingungMakanApa,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                    color: bgColor,
                                    borderRadius: BorderRadius.circular(10)),
                                child: const Icon(Icons.vibration,
                                    color: primaryColor)),
                            const SizedBox(height: 12),
                            Text('Bingung makan apa?',
                                style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold, fontSize: 13)),
                            Text('Acak rekomendasi',
                                style: GoogleFonts.poppins(
                                    fontSize: 11, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () =>
                          top3.isNotEmpty ? _bukaKompas(top3.first) : null,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: darkBrown,
                            borderRadius: BorderRadius.circular(16)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(10)),
                                child: const Icon(Icons.explore,
                                    color: Colors.amber)),
                            const SizedBox(height: 12),
                            Text('Kompas kuliner',
                                style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13)),
                            Text('Panah penunjuk arah',
                                style: GoogleFonts.poppins(
                                    fontSize: 11, color: Colors.white70)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16)),
                child: Row(
                  children: [
                    const Icon(Icons.notifications_active_outlined,
                        color: primaryColor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pengingat sekitar aktif',
                              style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold, fontSize: 12)),
                          Text('Notifikasi saat dekat warung dan jam tutup',
                              style: GoogleFonts.poppins(
                                  fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                    ),
                    Switch(
                        value: _pengingatAktif,
                        onChanged: _togglePengingat,
                        activeColor: primaryColor),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: GestureDetector(
                onTap: _bukaAsistenRasa,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: darkBrown,
                      borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: Colors.amber),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('ASISTEN RASA',
                                style: GoogleFonts.poppins(
                                    color: Colors.amber,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.5)),
                            Text('Tanya seputar makanan',
                                style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13)),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward,
                          color: Colors.white, size: 18),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _RibuanFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');

    if (digits.isEmpty) {
      return const TextEditingValue(text: '');
    }

    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }

    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}