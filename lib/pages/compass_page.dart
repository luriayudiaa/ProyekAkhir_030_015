import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../models.dart';

class CompassPage extends StatefulWidget {
  final Warung targetWarung;
  const CompassPage({super.key, required this.targetWarung});
  @override
  State<CompassPage> createState() => _CompassPageState();
}

class _CompassPageState extends State<CompassPage> {
  static const Color _primary = Color(0xFFC47959);
  static const Color _dark = Color(0xFF3B2418);
  static const Color _bg = Color(0xFFFAF2EA);

  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<MagnetometerEvent>? _magSub;
  StreamSubscription<Position>? _posSub;

  List<double> _gravity = [0, 0, 9.8];
  List<double> _magnet = [0, 0, 0];
  bool _hasAccel = false;
  bool _hasMag = false;

  double _ax = 0, _ay = 0, _az = 0;
  double _mx = 0, _my = 0, _mz = 0;

  double _heading = 0;
  bool _headingReady = false;

  Position? _posisi;
  double? _bearing; 
  double? _jarak; 
  String? _gpsError;
  String? _sensorError;

  bool _isShaking = false;
  int _shakeCount = 0;
  DateTime _lastShake = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _mulaiSensor();
    _mulaiGps();
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _magSub?.cancel();
    _posSub?.cancel();
    super.dispose();
  }

  void _mulaiSensor() {
    const alpha = 0.15; 

    _accelSub = accelerometerEventStream(
            samplingPeriod: SensorInterval.gameInterval)
        .listen((e) {
      _ax = e.x;
      _ay = e.y;
      _az = e.z;

      if (!_hasAccel) {
        _gravity = [e.x, e.y, e.z];
        _hasAccel = true;
      } else {
        _gravity = [
          _gravity[0] + alpha * (e.x - _gravity[0]),
          _gravity[1] + alpha * (e.y - _gravity[1]),
          _gravity[2] + alpha * (e.z - _gravity[2]),
        ];
      }

      final total = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
      final now = DateTime.now();
      if (total > 22 && now.difference(_lastShake).inMilliseconds > 1500) {
        _lastShake = now;
        _onShake();
      }
    }, onError: (_) {
      if (mounted) {
        setState(() =>
            _sensorError = 'Accelerometer tidak tersedia di perangkat ini.');
      }
    });

    _magSub = magnetometerEventStream(samplingPeriod: SensorInterval.uiInterval)
        .listen((e) {
      _mx = e.x;
      _my = e.y;
      _mz = e.z;

      if (!_hasMag) {
        _magnet = [e.x, e.y, e.z];
        _hasMag = true;
      } else {
        _magnet = [
          _magnet[0] + alpha * (e.x - _magnet[0]),
          _magnet[1] + alpha * (e.y - _magnet[1]),
          _magnet[2] + alpha * (e.z - _magnet[2]),
        ];
      }

      if (_hasAccel) {
        final raw = _hitungHeading(_gravity, _magnet);
        if (raw != null) {
          if (!_headingReady) {
            _heading = raw;
            _headingReady = true;
          } else {
            var d = raw - _heading;
            while (d > 180) d -= 360;
            while (d < -180) d += 360;
            _heading = (_heading + 0.2 * d + 360) % 360;
          }
        }
      }

      if (mounted) setState(() {});
    }, onError: (_) {
      if (mounted) {
        setState(() =>
            _sensorError = 'Magnetometer tidak tersedia di perangkat ini.');
      }
    });
  }

  double? _hitungHeading(List<double> a, List<double> m) {
    final ax = a[0], ay = a[1], az = a[2];
    final mx = m[0], my = m[1], mz = m[2];

    var hx = my * az - mz * ay;
    var hy = mz * ax - mx * az;
    var hz = mx * ay - my * ax;
    final normH = math.sqrt(hx * hx + hy * hy + hz * hz);
    if (normH < 0.1) return null; 
    hx /= normH;
    hy /= normH;
    hz /= normH;

    final normA = math.sqrt(ax * ax + ay * ay + az * az);
    if (normA == 0) return null;
    final nax = ax / normA;
    final naz = az / normA;

    final northY = naz * hx - nax * hz;

    final azimuth = math.atan2(hy, northY);
    return (azimuth * 180 / math.pi + 360) % 360;
  }

  void _onShake() {
    if (!mounted) return;
    setState(() {
      _isShaking = true;
      _shakeCount++;
    });
    _perbaruiPosisi().whenComplete(() {
      if (mounted) setState(() => _isShaking = false);
    });
  }

  Future<void> _mulaiGps() async {
    try {
      final aktif = await Geolocator.isLocationServiceEnabled();
      if (!aktif) {
        if (mounted) {
          setState(() => _gpsError = 'GPS belum aktif. Nyalakan lokasi di HP.');
        }
        return;
      }

      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) {
        izin = await Geolocator.requestPermission();
      }
      if (izin == LocationPermission.denied ||
          izin == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() => _gpsError =
              'Izin lokasi ditolak. Aktifkan izin lokasi di pengaturan aplikasi.');
        }
        return;
      }

      await _perbaruiPosisi();

      _posSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 3,
        ),
      ).listen(_setPosisi, onError: (_) {});
    } catch (e) {
      if (mounted) setState(() => _gpsError = 'Gagal membaca lokasi: $e');
    }
  }

  Future<void> _perbaruiPosisi() async {
    try {
      final p = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      _setPosisi(p);
    } catch (_) {}
  }

  void _setPosisi(Position p) {
    if (!mounted) return;
    final t = widget.targetWarung;
    setState(() {
      _posisi = p;
      _gpsError = null;
      _jarak =
          Geolocator.distanceBetween(p.latitude, p.longitude, t.lat, t.lng);
      _bearing =
          (Geolocator.bearingBetween(p.latitude, p.longitude, t.lat, t.lng) +
                  360) %
              360;
    });
  }

  double get _selisih {
    if (_bearing == null) return 0;
    var d = _bearing! - _heading;
    while (d > 180) d -= 360;
    while (d < -180) d += 360;
    return d;
  }

  bool get _lurus => _bearing != null && _headingReady && _selisih.abs() < 15;

  String _formatJarak(double m) =>
      m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';

  String _mataAngin(double deg) {
    const arah = [
      'Utara',
      'Timur Laut',
      'Timur',
      'Tenggara',
      'Selatan',
      'Barat Daya',
      'Barat',
      'Barat Laut'
    ];
    return arah[((deg + 22.5) / 45).floor() % 8];
  }


  @override
  Widget build(BuildContext context) {
    final siapKompas = _headingReady && _sensorError == null;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: Text('Menuju Warung',
            style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          IconButton(
            tooltip: 'Perbarui posisi',
            icon: const Icon(Icons.my_location, color: _primary),
            onPressed: _perbaruiPosisi,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: _isShaking ? 36 : 0,
              child: _isShaking
                  ? Center(
                      child: Text('📳 HP bergoyang! Memperbarui posisi...',
                          style: GoogleFonts.poppins(
                              color: Colors.orange,
                              fontWeight: FontWeight.bold,
                              fontSize: 13)),
                    )
                  : null,
            ),

            SizedBox(
              width: 280,
              height: 280,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.rotate(
                    angle: -_heading * math.pi / 180,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: _primary, width: 4),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 20)
                        ],
                      ),
                      child: Stack(
                        children: [
                          _huruf('U', Alignment.topCenter, Colors.red),
                          _huruf('T', Alignment.centerRight, _dark),
                          _huruf('S', Alignment.bottomCenter, _dark),
                          _huruf('B', Alignment.centerLeft, _dark),
                        ],
                      ),
                    ),
                  ),
                  Transform.rotate(
                    angle: _selisih * math.pi / 180,
                    child: Icon(
                      Icons.navigation,
                      size: 120,
                      color: !siapKompas || _bearing == null
                          ? Colors.grey.shade400
                          : (_lurus ? Colors.green : _primary),
                    ),
                  ),
                  const Icon(Icons.circle, size: 12, color: _dark),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Text(widget.targetWarung.nama,
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                    fontSize: 24, fontWeight: FontWeight.bold, color: _dark)),
            const SizedBox(height: 6),

            if (_sensorError != null)
              _pesan(_sensorError!, Colors.red)
            else if (_gpsError != null)
              _pesan(_gpsError!, Colors.red)
            else if (_bearing == null)
              _pesan('Mencari posisi GPS...', Colors.grey)
            else if (!siapKompas)
              _pesan('Menyiapkan sensor kompas...', Colors.grey)
            else
              _pesan(
                  _lurus
                      ? 'Lurus ke depan! Ikuti arah ini.'
                      : 'Putar badan sampai panah menunjuk ke atas.',
                  _lurus ? Colors.green : Colors.grey.shade700),

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                    child: _kartuInfo(Icons.straighten, 'Jarak',
                        _jarak == null ? '-' : _formatJarak(_jarak!))),
                const SizedBox(width: 12),
                Expanded(
                    child: _kartuInfo(
                        Icons.explore,
                        'Arah warung',
                        _bearing == null
                            ? '-'
                            : '${_bearing!.round()}° ${_mataAngin(_bearing!)}')),
              ],
            ),
            const SizedBox(height: 12),
            _kartuInfo(
                Icons.screen_rotation,
                'Arah HP-mu',
                _headingReady
                    ? '${_heading.round()}° ${_mataAngin(_heading)}'
                    : '-'),

            const SizedBox(height: 20),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('DATA SENSOR LIVE',
                      style: GoogleFonts.poppins(
                          fontSize: 10,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.bold,
                          color: _primary)),
                  const SizedBox(height: 8),
                  Text(
                      'Accelerometer (m/s²)\nX ${_ax.toStringAsFixed(2)}   Y ${_ay.toStringAsFixed(2)}   Z ${_az.toStringAsFixed(2)}',
                      style: GoogleFonts.poppins(fontSize: 12, height: 1.5)),
                  const SizedBox(height: 8),
                  Text(
                      'Magnetometer (µT)\nX ${_mx.toStringAsFixed(1)}   Y ${_my.toStringAsFixed(1)}   Z ${_mz.toStringAsFixed(1)}',
                      style: GoogleFonts.poppins(fontSize: 12, height: 1.5)),
                  const SizedBox(height: 8),
                  Text('Goyangan terdeteksi: $_shakeCount kali',
                      style: GoogleFonts.poppins(
                          fontSize: 12, color: Colors.grey.shade700)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Tips: goyangkan HP untuk memperbarui posisi. Jika arah kurang akurat, gerakkan HP membentuk angka 8 untuk kalibrasi.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  fontSize: 11, color: Colors.grey, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _huruf(String t, Alignment a, Color c) => Align(
        alignment: a,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Text(t,
              style: GoogleFonts.poppins(
                  fontSize: 18, fontWeight: FontWeight.bold, color: c)),
        ),
      );

  Widget _pesan(String t, Color c) => Text(t,
      textAlign: TextAlign.center,
      style: GoogleFonts.poppins(
          fontSize: 13, color: c, fontWeight: FontWeight.w500));

  Widget _kartuInfo(IconData i, String label, String nilai) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Icon(i, color: _primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: GoogleFonts.poppins(
                          fontSize: 11, color: Colors.grey)),
                  Text(nilai,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold, color: _dark)),
                ],
              ),
            ),
          ],
        ),
      );
}