import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class CurrencyService {
  static Map<String, double> _rates = {};
  
  static Future<Map<String, double>> getRates() async {
    if (_rates.isNotEmpty) return _rates;

    final prefs = await SharedPreferences.getInstance();
    final cachedAt = prefs.getString('rate_ts');
    final cachedJson = prefs.getString('rate_data');
    
    if (cachedAt != null && cachedJson != null) {
      final ts = DateTime.parse(cachedAt);
      if (DateTime.now().difference(ts).inHours < 24) {
        final decoded = jsonDecode(cachedJson) as Map<String, dynamic>;
        _rates = decoded.map((key, value) => MapEntry(key, (value as num).toDouble()));
        return _rates;
      }
    }
    
    try {
      final res = await http.get(Uri.parse(
          'https://api.frankfurter.dev/v1/latest?from=IDR&to=USD,EUR,GBP'));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final r = body['rates'] as Map<String, dynamic>;
        _rates = r.map((k, v) => MapEntry(k, (v as num).toDouble()));
        
        await prefs.setString('rate_data', jsonEncode(_rates));
        await prefs.setString('rate_ts', DateTime.now().toIso8601String());
        return _rates;
      }
    } catch (e) {
      
    }
    
    _rates = {'USD': 0.000062, 'EUR': 0.000057, 'GBP': 0.000049};
    return _rates;
  }

  static String formatKonversi(int idr, String code) {
    if (code == 'IDR') return 'Rp $idr';
    final r = _rates[code];
    if (r == null) return 'Rp $idr';
    final val = idr * r;
    return '$code ${val.toStringAsFixed(2)}';
  }

  static String _titik(num n) {
    final digits = n.round().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static String formatToIDR(double amount, String code) {
    if (code == 'IDR') return 'Rp ${_titik(amount)}';
    final r = _rates[code];
    if (r == null || r == 0) return 'Konversi tidak tersedia';

    final idr = amount / r; 
    
    return 'Konversi ke IDR: Rp ${_titik(idr)}';
  }
}