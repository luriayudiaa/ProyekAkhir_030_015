import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'notification_events.dart';

final FlutterLocalNotificationsPlugin _notificationsPlugin =
    FlutterLocalNotificationsPlugin();

bool _initialized = false;

const String _channelId = 'rasa_jogja_channel_v2';
const String _channelName = 'Notifikasi Rasa Jogja';
const String _channelDesc =
    'Level paspor, pengingat dekat warung, dan jam tutup warung.';

AndroidFlutterLocalNotificationsPlugin? get _android =>
    _notificationsPlugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

Future<void> initializeNotifications() async {
  if (_initialized) return;

  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

  const androidSettings = AndroidInitializationSettings('ic_stat_notif');

  const settings = InitializationSettings(
    android: androidSettings,
  );

  await _notificationsPlugin.initialize(
    settings: settings,
    onDidReceiveNotificationResponse: (response) {
      final p = response.payload;
      if (p != null && p.isNotEmpty) {
        notifikasiDiketuk.value = p;
      }
    },
  );

  final detail = await _notificationsPlugin.getNotificationAppLaunchDetails();

  if (detail?.didNotificationLaunchApp ?? false) {
    final p = detail!.notificationResponse?.payload;
    if (p != null && p.isNotEmpty) {
      notifikasiDiketuk.value = p;
    }
  }

  await _android?.createNotificationChannel(
    const AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.high,
    ),
  );

  _initialized = true;
  debugPrint('Notifikasi berhasil diinisialisasi.');
}

Future<bool> requestNotificationPermission() async {
  await initializeNotifications();

  final android = _android;

  final granted = await android?.requestNotificationsPermission();
  final notifOk = granted ?? await android?.areNotificationsEnabled() ?? false;

  return notifOk;
}

NotificationDetails _details() {
  const androidDetails = AndroidNotificationDetails(
    _channelId,
    _channelName,
    channelDescription: _channelDesc,
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_stat_notif',
    styleInformation: BigTextStyleInformation(''),
  );

  return const NotificationDetails(android: androidDetails);
}

Future<void> showNotification({
  required String title,
  required String body,
  int id = 0,
  String? payload,
}) async {
  try {
    await initializeNotifications();

    final enabled = await _android?.areNotificationsEnabled();

    if (enabled == false) {
      debugPrint('NOTIFIKASI GAGAL: izin notifikasi belum diberikan.');
      return;
    }

    await _notificationsPlugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _details(),
      payload: payload,
    );

    debugPrint('Notifikasi langsung berhasil ditampilkan: $title');
  } catch (e, stackTrace) {
    debugPrint('GAGAL MENAMPILKAN NOTIFIKASI: $e');
    debugPrintStack(stackTrace: stackTrace);
  }
}

Future<void> scheduleNotification({
  required int id,
  required String title,
  required String body,
  required Duration delay,
  String? payload,
}) async {
  try {
    await initializeNotifications();

    final enabled = await _android?.areNotificationsEnabled();

    if (enabled == false) {
      debugPrint('REMINDER GAGAL: izin notifikasi belum diberikan.');
      return;
    }

    final waktu = tz.TZDateTime.now(tz.local).add(delay);

    debugPrint('Menjadwalkan reminder: $title');
    debugPrint('ID reminder: $id');
    debugPrint('Waktu reminder: $waktu');
    debugPrint('Jeda reminder: ${delay.inSeconds} detik');

    await _zoned(id, title, body, waktu, null, payload, alarmClock: true);

    debugPrint('Reminder berhasil dijadwalkan: $title');
  } catch (e, stackTrace) {
    debugPrint('GAGAL MENJADWALKAN REMINDER: $e');
    debugPrintStack(stackTrace: stackTrace);
  }
}

Future<void> scheduleDaily({
  required int id,
  required int hour,
  required int minute,
  required String title,
  required String body,
  String? payload,
}) async {
  try {
    await initializeNotifications();

    final now = tz.TZDateTime.now(tz.local);

    var waktu = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (waktu.isBefore(now)) {
      waktu = waktu.add(const Duration(days: 1));
    }

    await _zoned(id, title, body, waktu, DateTimeComponents.time, payload);

    debugPrint('Reminder harian berhasil dijadwalkan: $title');
  } catch (e, stackTrace) {
    debugPrint('GAGAL MENJADWALKAN REMINDER HARIAN: $e');
    debugPrintStack(stackTrace: stackTrace);
  }
}

Future<void> _zoned(
  int id,
  String title,
  String body,
  tz.TZDateTime waktu,
  DateTimeComponents? ulang,
  String? payload, {
  bool alarmClock = false,
}) async {
  Future<void> jadwal(AndroidScheduleMode mode) {
    return _notificationsPlugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: waktu,
      notificationDetails: _details(),
      androidScheduleMode: mode,
      matchDateTimeComponents: ulang,
      payload: payload,
    );
  }

  bool bisaTepat = true;
  try {
    bisaTepat = await _android?.canScheduleExactNotifications() ?? true;
  } catch (_) {}

  if (!bisaTepat) {
    debugPrint(
      'PERINGATAN: izin "Alarm & pengingat" belum aktif. '
      'Reminder bisa telat. Aktifkan di Setelan > Aplikasi > Rasa Jogja.',
    );
  }

  if (bisaTepat && alarmClock) {
    try {
      await jadwal(AndroidScheduleMode.alarmClock);
      debugPrint('Alarm clock berhasil dibuat: $title');
      return;
    } catch (e) {
      debugPrint('Alarm clock gagal, mencoba alarm tepat: $e');
    }
  }

  try {
    if (bisaTepat) {
      await jadwal(AndroidScheduleMode.exactAllowWhileIdle);
      debugPrint('Alarm tepat berhasil dibuat: $title');
      return;
    }
  } catch (e) {
    debugPrint('Alarm tepat gagal, mencoba alarm tidak tepat: $e');
  }

  try {
    await jadwal(AndroidScheduleMode.inexactAllowWhileIdle);
    debugPrint('Alarm tidak tepat berhasil dibuat: $title');
  } catch (e, stackTrace) {
    debugPrint('KEDUA JENIS ALARM GAGAL: $e');
    debugPrintStack(stackTrace: stackTrace);
    rethrow;
  }
}

Future<void> cancelNotification(int id) async {
  try {
    await initializeNotifications();
    await _notificationsPlugin.cancel(id: id);
    debugPrint('Notifikasi dengan ID $id dibatalkan.');
  } catch (e, stackTrace) {
    debugPrint('GAGAL MEMBATALKAN NOTIFIKASI: $e');
    debugPrintStack(stackTrace: stackTrace);
  }
}

Future<void> cancelAllNotifications() async {
  try {
    await initializeNotifications();
    await _notificationsPlugin.cancelAll();
    debugPrint('Semua notifikasi berhasil dibatalkan.');
  } catch (e, stackTrace) {
    debugPrint('GAGAL MEMBATALKAN SEMUA NOTIFIKASI: $e');
    debugPrintStack(stackTrace: stackTrace);
  }
}