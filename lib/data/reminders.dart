import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Un aviso programado: suena en [when] (hora local del teléfono).
class ReminderItem {
  final int id;
  final DateTime when;
  final String title;
  final String body;
  const ReminderItem({required this.id, required this.when, required this.title, required this.body});
}

/// Programa avisos locales. En las pruebas se usa una versión que no hace nada.
abstract class ReminderScheduler {
  /// Pide permiso para mostrar notificaciones. Devuelve si quedó concedido.
  Future<bool> requestPermission();

  /// Reemplaza TODOS los avisos programados por [items].
  Future<void> replaceAll(List<ReminderItem> items);
}

class LocalReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final name = (await FlutterTimezone.getLocalTimezone()).identifier;
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('America/Bogota'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    try {
      await _init();
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return (await android.requestNotificationsPermission()) ?? false;
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return (await ios.requestPermissions(alert: true, sound: true)) ?? false;
      }
      return false;
    } catch (e) {
      debugPrint('No se pudo pedir permiso de notificaciones: $e');
      return false;
    }
  }

  @override
  Future<void> replaceAll(List<ReminderItem> items) async {
    try {
      await _init();
      await _plugin.cancelAllPendingNotifications();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'cobros',
          'Cobros y suscripciones',
          channelDescription: 'Avisos antes de que se cobre una suscripción o gasto recurrente',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      );
      for (final r in items) {
        await _plugin.zonedSchedule(
          id: r.id,
          scheduledDate: tz.TZDateTime.from(r.when, tz.local),
          notificationDetails: details,
          // Aproximado: no exige el permiso de alarmas exactas.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: r.title,
          body: r.body,
        );
      }
    } catch (e) {
      // Los avisos nunca deben romper la app.
      debugPrint('No se pudieron programar los recordatorios: $e');
    }
  }
}
