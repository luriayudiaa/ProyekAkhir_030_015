import 'package:intl/intl.dart';

class TimeService {
  static String konversiJamBuka(String jamBuka, String zone) {
    try {
      final parts = jamBuka.split('-');
      if (parts.length != 2) return jamBuka;

      final startStr = parts[0].trim();
      final endStr = parts[1].trim();

      final startWib = _hitungWib(startStr);
      final endWib = _hitungWib(endStr);

      int offsetJam = 0;
      if (zone == 'WITA') {
        offsetJam = 1;
      } else if (zone == 'WIT') {
        offsetJam = 2;
      } else if (zone == 'London') {
        offsetJam =
            -7; 
      } else {
        offsetJam = 0; 
      }

      final startTarget = _geserJam(startWib, offsetJam);
      final endTarget = _geserJam(endWib, offsetJam);

      return '${startTarget} - ${endTarget}';
    } catch (e) {
      return jamBuka;
    }
  }

  static DateTime _hitungWib(String timeStr) {
    final hm = timeStr.split(':');
    final hour = int.parse(hm[0]);
    final minute = int.parse(hm[1]);
    return DateTime(2000, 1, 1, hour, minute);
  }

  static String _geserJam(DateTime waktuAsal, int offset) {
    final newTime = waktuAsal.add(Duration(hours: offset));

    final hour = newTime.hour.toString().padLeft(2, '0');
    final minute = newTime.minute.toString().padLeft(2, '0');

    return '$hour.$minute';
  }
}
