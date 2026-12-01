import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../models.dart';
import 'warung_image.dart';
import '../data_service.dart';

class WarungCard extends StatelessWidget {
  final Warung warung;
  final LatLng me;
  final String mataUang;
  final VoidCallback onTap;

  const WarungCard({
    super.key,
    required this.warung,
    required this.me,
    required this.mataUang,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final m = DataService.jarakMeter(me.latitude, me.longitude, warung.lat, warung.lng);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 210,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                WarungImage(warung.urlFoto, height: 110, width: double.infinity),
                Positioned(
                  top: 8, right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
                    child: Text(warung.kategori,
                        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(warung.nama, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text('${(m / 1000).toStringAsFixed(1)} km',
                          style: const TextStyle(
                              fontSize: 11, color: Colors.grey)),
                      const Spacer(),
                      if (warung.rating > 0) ...[
                        const Icon(Icons.star_rounded,
                            size: 14, color: Color(0xFFF5A623)),
                        const SizedBox(width: 2),
                        Text(warung.rating.toStringAsFixed(1),
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('Rp ${warung.hargaMin} - ${warung.hargaMax}',
                      style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}