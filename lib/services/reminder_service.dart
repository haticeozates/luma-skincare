import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/luma_models.dart';

class ReminderService {
  ReminderService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    // K8: without this the timezone package treats "local" as UTC, so a
    // 09:00 reminder fired at 12:00 in Türkiye (seen in the simulator).
    tz.setLocalLocation(deviceLocation());
    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      // The permission prompt appears only when the user turns reminders on
      // (see scheduleDaily), never at app start.
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(settings: initializationSettings);
    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final iOS = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final macOS = _plugin
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >();

    final androidResult = await android?.requestNotificationsPermission();
    final iOSResult = await iOS?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
    final macOSResult = await macOS?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
    return androidResult ?? iOSResult ?? macOSResult ?? true;
  }

  /// Schedules the two daily reminders. Returns false, scheduling nothing, when the
  /// system notification permission is not granted (K7); true otherwise.
  Future<bool> scheduleDaily(ReminderSettings settings) async {
    await initialize();
    await cancelAll();
    if (!settings.isEnabled) return true;
    final granted = await requestPermissions();
    if (!granted) return false;
    await _schedule(
      id: 101,
      hour: settings.morningHour,
      minute: settings.morningMinute,
      title: 'Luma sabah rutinin hazır',
      body: 'Temizle, nemlendir ve SPF adımını sakin sakin tamamla.',
    );
    await _schedule(
      id: 102,
      hour: settings.nightHour,
      minute: settings.nightMinute,
      title: 'Luma akşam rutinin',
      body: 'Bugünkü cilt hissini not al ve akşam rutinini tamamla.',
    );
    return true;
  }

  Future<void> cancelAll() async {
    await initialize();
    await _plugin.cancel(id: 101);
    await _plugin.cancel(id: 102);
  }

  Future<void> _schedule({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: _nextInstance(hour, minute),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'luma_routine_reminders',
          'Luma rutin hatırlatmaları',
          channelDescription: 'Sabah ve akşam cilt bakım rutin hatırlatmaları',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// Picks a time zone whose current offset equals the device's (no extra
  /// package needed). Prefers a zone that also has the device's abbreviation,
  /// then the alphabetically first match, so the choice is stable. Known
  /// limit: if two zones share today's offset but switch daylight saving at
  /// different dates, reminders may shift by an hour after the switch until
  /// they are saved again.
  static tz.Location deviceLocation({DateTime? now}) {
    final current = now ?? DateTime.now();
    final offset = current.timeZoneOffset;
    final abbreviation = current.timeZoneName;
    final epoch = current.millisecondsSinceEpoch;
    final locations = tz.timeZoneDatabase.locations;
    final exact = locations[abbreviation];
    if (exact != null && exact.timeZone(epoch).offset == offset) {
      return exact;
    }
    tz.Location? sameOffset;
    for (final name in locations.keys.toList()..sort()) {
      final location = locations[name]!;
      final zone = location.timeZone(epoch);
      if (zone.offset != offset) continue;
      if (zone.abbreviation == abbreviation) return location;
      sameOffset ??= location;
    }
    return sameOffset ?? tz.UTC;
  }

  tz.TZDateTime _nextInstance(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
