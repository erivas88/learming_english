import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../data/db/database_helper.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;
  NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    // Initialize Timezone
    tz.initializeTimeZones();
    
    // Initialize Settings
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    const initSettings = InitializationSettings(android: androidInit, iOS: iosInit);

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        // Handle notification tap if needed
      },
    );

    // Schedule the reminder
    await scheduleDailySRSCheck();
  }

  /// Schedules a notification for 18:00 if there are words due.
  Future<void> scheduleDailySRSCheck() async {
    final wordsDue = await DatabaseHelper.instance.getWordsDue();
    
    if (wordsDue.isNotEmpty) {
      final scheduledTime = _nextInstanceOfSixPM();
      
      await _plugin.zonedSchedule(
        100,
        '📚 Repaso Pendiente',
        '¡Tienes ${wordsDue.length} palabras pendientes por afianzar! Entra a repasarlas.',
        scheduledTime,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'srs_channel',
            'Srs Reminders',
            channelDescription: 'Daily vocabulary review reminders',
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time, // Repeat daily at the same time
      );
    } else {
      // If no words due, we can cancel existing ones to avoid false alerts
      await _plugin.cancel(100);
    }
  }

  tz.TZDateTime _nextInstanceOfSixPM() {
    final tz.Location location = tz.local;
    final tz.TZDateTime now = tz.TZDateTime.now(location);
    tz.TZDateTime scheduledDate =
        tz.TZDateTime(location, now.year, now.month, now.day, 18);
    
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  // Helper for immediate test
  Future<void> showTestNotification() async {
    await _plugin.show(
      999,
      'Test Notification',
      'This is a test to verify notifications are working.',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'test_channel',
          'Test Channel',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
    );
  }
}
