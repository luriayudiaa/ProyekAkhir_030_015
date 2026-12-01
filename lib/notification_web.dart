import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

Future<void> initializeNotifications() async {
}

Future<bool> requestNotificationPermission() async {
  if (!web.window.navigator.userAgent.isA<JSString>()) {
    return false;
  }

  final permission = web.Notification.permission;

  if (permission == 'granted') return true;
  if (permission == 'denied') return false;

  final result = await web.Notification.requestPermission().toDart;
  return result == 'granted';
}

Future<void> showNotification({
  required String title,
  required String body,
  int id = 0,
  String? payload,
}) async {
  if (web.Notification.permission != 'granted') return;

  web.Notification(
    title,
    web.NotificationOptions(body: body),
  );
}

final Map<int, Timer> _timers = {};

Future<void> scheduleNotification({
  required int id,
  required String title,
  required String body,
  required Duration delay,
  String? payload,
}) async {
  _timers[id]?.cancel();
  _timers[id] = Timer(delay, () {
    showNotification(title: title, body: body, id: id);
  });
}

Future<void> scheduleDaily({
  required int id,
  required int hour,
  required int minute,
  required String title,
  required String body,
  String? payload,
}) async {
}

Future<void> cancelNotification(int id) async {
  _timers.remove(id)?.cancel();
}

Future<void> cancelAllNotifications() async {
  for (final t in _timers.values) {
    t.cancel();
  }
  _timers.clear();
}