import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'models.dart';

class DataService {
  static List<Warung> _cache = [];

  static Future<List<Warung>> loadWarung() async {
    if (_cache.isNotEmpty) return _cache;
    final raw = (await rootBundle.loadString('assets/data_resto.csv'))
        .replaceAll('\uFEFF', '')
        .replaceAll('\r\n', '\n');
    final rows = const CsvToListConverter(eol: '\n').convert(raw);
    _cache = rows
        .skip(1)
        .where((r) => r.length >= 11)
        .map((r) => Warung.fromRow(r))
        .toList();
    return _cache;
  }

  static double jarakMeter(double lat1, double lng1, double lat2, double lng2) {
    const distance = Distance();
    return distance.as(
        LengthUnit.Meter, LatLng(lat1, lng1), LatLng(lat2, lng2));
  }

  static List<Warung> cari(List<Warung> list, String q, {String? kategori}) {
    return list.where((w) {
      final matchQ = q.isEmpty ||
          w.nama.toLowerCase().contains(q.toLowerCase()) ||
          w.kulinerUtama.toLowerCase().contains(q.toLowerCase());
      final matchK = kategori == null ||
          kategori == 'Semua' ||
          w.kategori == kategori;
      return matchQ && matchK;
    }).toList();
  }
}