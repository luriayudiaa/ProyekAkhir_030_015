import 'package:shared_preferences/shared_preferences.dart';

import 'notification_service.dart';

class LevelService {
  static const String _levelKey = 'level_paspor_terakhir';

  static const List<int> _batas = [0, 3, 6, 10, 20];
  static const List<String> _nama = [
    'Pemula',
    'Pencicip Kuliner',
    'Penjelajah Rasa',
    'Master Kuliner',
    'Legenda Kuliner',
  ];

  static int getLevelNumber(int jumlahStempel) {
    int level = 1;
    for (int i = 0; i < _batas.length; i++) {
      if (jumlahStempel >= _batas[i]) level = i + 1;
    }
    return level;
  }

  static String getLevelName(int jumlahStempel) {
    return _nama[getLevelNumber(jumlahStempel) - 1];
  }

  static int? stempelLevelBerikutnya(int jumlahStempel) {
    final level = getLevelNumber(jumlahStempel);
    return level < _batas.length ? _batas[level] : null;
  }

  static String? namaLevelBerikutnya(int jumlahStempel) {
    final level = getLevelNumber(jumlahStempel);
    return level < _nama.length ? _nama[level] : null;
  }

  static Future<void> checkLevel(int jumlahStempel) async {
    final prefs = await SharedPreferences.getInstance();

    final levelSekarang = getLevelNumber(jumlahStempel);

    final levelSebelumnya =
        prefs.getInt(_levelKey) ?? getLevelNumber(jumlahStempel - 1);

    if (levelSekarang > levelSebelumnya) {
      await NotificationService.showLevelUp(
        level: getLevelName(jumlahStempel),
        jumlahStempel: jumlahStempel,
      );
    }

    await prefs.setInt(_levelKey, levelSekarang);
  }

  static String getCurrentLevel(int jumlahStempel) {
    return getLevelName(jumlahStempel);
  }
}