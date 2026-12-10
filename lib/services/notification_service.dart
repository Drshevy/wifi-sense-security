import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Fires the local "motion detected" notification. Abstract for testability.
abstract class AlertNotifier {
  Future<void> init();
  Future<void> showMotionAlert();
}

class LocalAlertNotifier implements AlertNotifier {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  @override
  Future<void> init() async {
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      await _plugin.initialize(settings: settings);
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {
      _ready = false; // unsupported platform (e.g. desktop/test)
    }
  }

  @override
  Future<void> showMotionAlert() async {
    if (!_ready) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'motion_alerts',
        'התראות תנועה',
        channelDescription: 'התראה כשמזוהה תנועה בזמן שהמערכת דרוכה',
        importance: Importance.max,
        priority: Priority.high,
        fullScreenIntent: true,
        category: AndroidNotificationCategory.alarm,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );
    try {
      await _plugin.show(
        id: 1,
        title: '🚨 זוהתה תנועה בבית!',
        body: 'המערכת הייתה דרוכה. פתחו את האפליקציה כדי לבדוק.',
        notificationDetails: details,
      );
    } catch (_) {}
  }
}
