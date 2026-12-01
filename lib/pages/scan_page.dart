
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../gemini_service.dart';

const Color primaryColor = Color(0xFFC47959);
const Color bgColor = Color(0xFFFAF2EA);
const Color darkBrown = Color(0xFF3B2418);

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  bool _loading = false;
  Uint8List? _imageBytes;

  String? _namaMakanan;
  String? _deskripsi;
  String? _rasa;
  String? _halal;

  String _mimeType = 'image/jpeg';

  Future<void> _ambilFoto(ImageSource source) async {
    try {
      final picker = ImagePicker();

      final file = await picker.pickImage(
        source: source,
        imageQuality: 85,
      );

      if (file == null || !mounted) return;

      final bytes = await file.readAsBytes();
      final lower = file.name.toLowerCase();

      _mimeType = file.mimeType ??
          (lower.endsWith('.png')
              ? 'image/png'
              : lower.endsWith('.webp')
                  ? 'image/webp'
                  : 'image/jpeg');

      setState(() {
        _imageBytes = bytes;
        _loading = true;
        _namaMakanan = null;
        _deskripsi = null;
        _rasa = null;
        _halal = null;
      });

      await _analisisGambar(bytes);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _namaMakanan = 'Gagal Menganalisis';
        _deskripsi = 'Gagal mengambil gambar: $e';
        _rasa = '-';
        _halal = '-';
      });
    }
  }

  Future<void> _analisisGambar(Uint8List bytes) async {
    if (!GeminiService.punyaKey) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _namaMakanan = 'API Key Kosong';
        _deskripsi =
            'Pastikan file .env sudah dibuat dan diisi dengan benar.';
        _rasa = '-';
        _halal = '-';
      });
      return;
    }

    try {
      final base64Image = base64Encode(bytes);

      final prompt = """
Anda adalah ahli kuliner Yogyakarta. Analisis gambar makanan ini.
Berikan jawaban HANYA dalam format JSON tanpa markdown.
Format JSON:
{
  "nama": "Nama Makanan",
  "deskripsi": "Deskripsi singkat 2 kalimat tentang asal-usul dan bahan.",
  "rasa": "Manis - Gurih (atau sesuai gambar)",
  "halal": "Halal / Tidak Halal / Umumnya Halal"
}
Jika gambar bukan makanan, kembalikan:
{"nama": "Bukan Makanan"}
""";

      final textResponse = await GeminiService.generate(
        contents: [
          {
            "parts": [
              {"text": prompt},
              {
                "inline_data": {
                  "mime_type": _mimeType,
                  "data": base64Image,
                }
              }
            ]
          }
        ],
        json: true,
      );

      final cleaned = textResponse
          .replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();

      final jsonHasil = jsonDecode(cleaned);

      if (jsonHasil['nama'] == 'Bukan Makanan') {
        if (!mounted) return;

        setState(() {
          _loading = false;
          _namaMakanan = 'Bukan Makanan';
          _deskripsi =
              'Sistem tidak menemukan makanan pada gambar ini. '
              'Pastikan gambar berisi makanan.';
          _rasa = '-';
          _halal = '-';
        });
        return;
      }

      if (!mounted) return;

      setState(() {
        _loading = false;
        _namaMakanan = jsonHasil['nama']?.toString();
        _deskripsi = jsonHasil['deskripsi']?.toString();
        _rasa = jsonHasil['rasa']?.toString();
        _halal = jsonHasil['halal']?.toString();
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _namaMakanan = 'Gagal Menganalisis';
        _deskripsi =
            e.toString().replaceFirst('Exception: ', '');
        _rasa = '-';
        _halal = '-';
      });
    }
  }

  void _scanLagi() {
    setState(() {
      _imageBytes = null;
      _namaMakanan = null;
      _deskripsi = null;
      _rasa = null;
      _halal = null;
      _loading = false;
      _mimeType = 'image/jpeg';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'KENALI KULINERMU',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  letterSpacing: 2,
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Scan dengan AI',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: darkBrown,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Arahkan kamera ke makanan. Kami akan membantu '
                'mengenali hidangan dan kisah di baliknya.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),

              Container(
                height: 300,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(24),
                  image: _imageBytes != null
                      ? DecorationImage(
                          image: MemoryImage(_imageBytes!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _imageBytes == null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.camera_alt,
                              size: 50,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Belum ada foto',
                              style: GoogleFonts.poppins(
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: darkBrown,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                        ),
                      ),
                      onPressed: _loading
                          ? null
                          : () => _ambilFoto(ImageSource.camera),
                      icon: const Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                      ),
                      label: Text(
                        'Kamera',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(
                            color: primaryColor,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                        ),
                      ),
                      onPressed: _loading
                          ? null
                          : () => _ambilFoto(ImageSource.gallery),
                      icon: const Icon(
                        Icons.photo_library,
                        color: primaryColor,
                      ),
                      label: Text(
                        'Galeri',
                        style: GoogleFonts.poppins(
                          color: primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (_loading) ...[
                const SizedBox(height: 32),
                const Center(
                  child: CircularProgressIndicator(
                    color: primaryColor,
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    'AI sedang menganalisis gambar...',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ],

              if (!_loading && _namaMakanan != null) ...[
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _namaMakanan == 'Bukan Makanan' ||
                                  _namaMakanan == 'Gagal Menganalisis' ||
                                  _namaMakanan == 'API Key Kosong'
                              ? Colors.orange.shade50
                              : Colors.green.shade50,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              size: 14,
                              color: _namaMakanan == 'Bukan Makanan' ||
                                      _namaMakanan == 'Gagal Menganalisis' ||
                                      _namaMakanan == 'API Key Kosong'
                                  ? Colors.orange.shade700
                                  : Colors.green.shade700,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Hasil AI Vision',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: _namaMakanan == 'Bukan Makanan' ||
                                        _namaMakanan == 'Gagal Menganalisis' ||
                                        _namaMakanan == 'API Key Kosong'
                                    ? Colors.orange.shade700
                                    : Colors.green.shade700,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _namaMakanan!,
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: darkBrown,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _deskripsi ?? '-',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Divider(
                        color: Color(0xFFEEEEEE),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Rasa',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              _rasa ?? '-',
                              textAlign: TextAlign.end,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: darkBrown,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Umumnya',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              _halal ?? '-',
                              textAlign: TextAlign.end,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: darkBrown,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(27),
                      ),
                    ),
                    onPressed: _scanLagi,
                    icon: const Icon(
                      Icons.crop_free,
                      color: Colors.white,
                    ),
                    label: Text(
                      'Scan makanan lain',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F0E5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.orange.shade200,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome,
                      color: primaryColor,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tips hasil terbaik',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: darkBrown,
                            ),
                          ),
                          Text(
                            'Pastikan cahaya cukup dan seluruh '
                            'hidangan terlihat jelas.',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
