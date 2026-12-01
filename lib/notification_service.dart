import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static const int pomodoroId = 100;
  static const int breakId = 101;
  static const int dailyReminderId = 200;
  static const int streakReminderId = 201;

  // INITIALISATION

  static Future<void> initialize() async {
    if (!supported || _initialized) return;

    tz.initializeTimeZones();

    try {
      final timezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Africa/Tunis'));
    }

    const android = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const settings = InitializationSettings(
      android: android,
      iOS: ios,
    );

    await _plugin.initialize(settings: settings);

    _initialized = true;
  }

  // PERMISSIONS

  static Future<bool> requestPermissions() async {
    if (!supported) return false;

    await initialize();

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      return await android?.requestNotificationsPermission() ??
          false;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();

      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }

    return false;
  }

  // STYLE DES NOTIFICATIONS

  static const NotificationDetails _details =
      NotificationDetails(
    android: AndroidNotificationDetails(
      'lolli_study_reminders',
      'Lolli Study',
      channelDescription:
          'Notifications de concentration et rappels',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  // NOTIFICATION IMMEDIATE

  static Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!supported) return;

    await initialize();

    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _details,
    );
  }

  // NOTIFICATION PROGRAMMEE

  static Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime date,
  }) async {
    if (!supported) return;

    await initialize();

    if (!date.isAfter(DateTime.now())) return;

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(date, tz.local),
      notificationDetails: _details,
      androidScheduleMode:
          AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  // FIN DU POMODORO

  static Future<void> schedulePomodoro(
    int remainingSeconds,
  ) async {
    await cancelTimerNotifications();

    if (remainingSeconds <= 0) return;

    await schedule(
      id: pomodoroId,
      title: 'Pomodoro terminé ! 🎉',
      body: 'Bravo ! Prends une petite pause.',
      date: DateTime.now().add(
        Duration(seconds: remainingSeconds),
      ),
    );
  }

  // FIN DE LA PAUSE

  static Future<void> scheduleBreak(
    int remainingSeconds,
  ) async {
    await cancelTimerNotifications();

    if (remainingSeconds <= 0) return;

    await schedule(
      id: breakId,
      title: 'Pause terminée 💜',
      body: 'Prêt pour une nouvelle session de focus ?',
      date: DateTime.now().add(
        Duration(seconds: remainingSeconds),
      ),
    );
  }

  // CALCUL DE LA PROCHAINE HEURE

  static tz.TZDateTime _nextTime(
    int hour,
    int minute,
  ) {
    final now = tz.TZDateTime.now(tz.local);

    var date = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (!date.isAfter(now)) {
      date = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + 1,
        hour,
        minute,
      );
    }

    return date;
  }

  // RAPPEL QUOTIDIEN

  static Future<void> dailyReminder({
    int hour = 18,
    int minute = 0,
  }) async {
    if (!supported) return;

    await initialize();

    await _plugin.zonedSchedule(
      id: dailyReminderId,
      title: 'Time to focus! 📚',
      body: 'Chaque minute compte. Étudie avec Lolli Study.',
      scheduledDate: _nextTime(hour, minute),
      notificationDetails: _details,
      androidScheduleMode:
          AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  // RAPPEL DU STREAK

  static Future<void> streakReminder({
    int hour = 21,
    int minute = 0,
  }) async {
    if (!supported) return;

    await schedule(
      id: streakReminderId,
      title: 'Protège ton streak ! 🔥',
      body: 'Pense à atteindre ton minimum quotidien.',
      date: _nextTime(hour, minute),
    );
  }

  // ANNULATION

  static Future<void> cancel(int id) async {
    if (!supported) return;

    await initialize();

    await _plugin.cancel(id: id);
  }

  static Future<void> cancelTimerNotifications() async {
    await cancel(pomodoroId);
    await cancel(breakId);
  }

  static Future<void> cancelAll() async {
    if (!supported) return;

    await initialize();

    await _plugin.cancelAll();
  }
}