class Warung {
  final int id;
  final String nama;
  final String kulinerUtama;
  final String deskripsi;
  final String urlFoto;
  final double lat;
  final double lng;
  final String alamat;
  final String jamBuka;
  final int hargaMin;
  final int hargaMax;
  final double rating;

  Warung({
    required this.id,
    required this.nama,
    required this.kulinerUtama,
    required this.deskripsi,
    required this.urlFoto,
    required this.lat,
    required this.lng,
    required this.alamat,
    required this.jamBuka,
    required this.hargaMin,
    required this.hargaMax,
    this.rating = 0,
  });

  factory Warung.fromRow(List<dynamic> r) => Warung(
        id: int.parse(r[0].toString()),
        nama: r[1].toString().trim(),
        kulinerUtama: r[2].toString().trim(),
        deskripsi: r[3].toString(),
        urlFoto: r[4].toString().trim(),
        lat: double.parse(r[5].toString()),
        lng: double.parse(r[6].toString()),
        alamat: r[7].toString(),
        jamBuka: r[8].toString().trim(),
        hargaMin: int.parse(r[9].toString()),
        hargaMax: int.parse(r[10].toString()),
        rating: r.length > 11
            ? (double.tryParse(r[11].toString().trim().replaceAll(',', '.')) ??
                0)
            : 0,
      );

  String get kategori {
    final k = kulinerUtama.toLowerCase();
    if (k.contains('wedang') || k.contains('ronde') || k.contains('dawet')) {
      return 'Minuman';
    }
    if (k.contains('bakpia') ||
        k.contains('jajan') ||
        k.contains('jadah') ||
        k.contains('yangko') ||
        k.contains('kipo') ||
        k.contains('thiwul') ||
        k.contains('geblek')) {
      return 'Jajanan';
    }
    return 'Makanan';
  }
}

class PasporBlock {
  final String userId;
  final int locationId;
  final String namaWarung;
  final DateTime timestamp;
  final String prevHash;
  final String hash;

  PasporBlock({
    required this.userId,
    required this.locationId,
    required this.namaWarung,
    required this.timestamp,
    required this.prevHash,
    required this.hash,
  });

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'location_id': locationId,
        'nama_warung': namaWarung,
        'timestamp': timestamp.toIso8601String(),
        'prev_hash': prevHash,
        'hash': hash,
      };

  factory PasporBlock.fromJson(Map<String, dynamic> j) => PasporBlock(
        userId: j['user_id'].toString(),
        locationId: int.parse(j['location_id'].toString()),
        namaWarung: j['nama_warung'] ?? 'Warung',
        timestamp:
            DateTime.parse((j['created_at'] ?? j['timestamp']).toString()),
        prevHash: j['prev_hash'] ?? '',
        hash: j['hash'] ?? '',
      );
}