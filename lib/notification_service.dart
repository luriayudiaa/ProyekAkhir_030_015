import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notification_mobile.dart'
    if (dart.library.html) 'notification_web.dart' as platform;

class NotificationService {
  NotificationService._();

  static const int idLevelNaik =
      10; 
  static const int idPengingatDetail = 3000;
  static const int idTindakLanjutCheckin = 3001;
  static const int idMakanSiang = 3100; 
  static const int idMakanMalam = 3101;

  static Future<void> initializeNotifications() async {
    await platform.initializeNotifications();
  }

  static Future<bool> requestNotificationPermission() async {
    return await platform.requestNotificationPermission();
  }

  
  static Future<bool> _aktif() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('profile_notifikasi') ?? true;
  }

  static Future<void> showNotification({
    required String title,
    required String body,
    int id = 0,
    String? payload,
  }) async {
    if (!await _aktif()) {
      debugPrint(
        'Notifikasi "$title" dilewati: dimatikan lewat toggle Profil.',
      );
      return;
    }

    await platform.showNotification(
      title: title,
      body: body,
      id: id,
      payload: payload,
    );
  }

  static Future<void> jadwalkan({
    required int id,
    required String title,
    required String body,
    required Duration delay,
    String? payload,
  }) async {
    if (!await _aktif()) {
      debugPrint(
        'Reminder "$title" dilewati: dimatikan lewat toggle Profil.',
      );
      return;
    }

    await platform.scheduleNotification(
      id: id,
      title: title,
      body: body,
      delay: delay,
      payload: payload,
    );
  }

  static Future<void> batalkan(int id) => platform.cancelNotification(id);

  static Future<void> batalkanSemua() => platform.cancelAllNotifications();

  static Future<void> jadwalkanPengingatHarian() async {
    if (!await _aktif()) {
      debugPrint(
        'Pengingat harian dilewati: dimatikan lewat toggle Profil.',
      );
      return;
    }

    await platform.scheduleDaily(
      id: idMakanSiang,
      hour: 11,
      minute: 30,
      title: 'Waktunya makan siang!',
      body:
          'Bingung mau makan apa? Buka Rasa Jogja lalu goyang HP untuk rekomendasi warung.',
      payload: 'acak',
    );
    await platform.scheduleDaily(
      id: idMakanMalam,
      hour: 18,
      minute: 0,
      title: 'Makan malam di mana ya?',
      body:
          'Goyang HP di tab Jelajah, dan Rasa Jogja pilihkan warung untukmu.',
      payload: 'acak',
    );
  }

  static Future<void> showLevelUp({
    required String level,
    required int jumlahStempel,
  }) async {
    await showNotification(
      id: idLevelNaik,
      payload: 'paspor',
      title: 'Level Paspor Naik!',
      body:
          'Selamat! Kamu mencapai level $level dengan $jumlahStempel stempel.',
    );
  }
}