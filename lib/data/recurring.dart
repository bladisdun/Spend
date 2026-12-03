import 'dart:math' as math;

import 'models.dart';
import 'yield.dart' show addDays, dateOnly;

/// Un cobro concreto en una fecha concreta.
class Occurrence {
  final Recurring recurring;
  final DateTime date;
  const Occurrence(this.recurring, this.date);
}

/// Fecha del cobro siguiente a [current]. En las mensuales se respeta [anchorDay]:
/// un cobro del 31 cae el 28 en febrero y vuelve al 31 en marzo.
DateTime nextOccurrence(DateTime current, Frequency f, int anchorDay) {
  if (f == Frequency.weekly) return addDays(dateOnly(current), 7);
  final total = current.year * 12 + (current.month - 1) + f.months;
  final y = total ~/ 12;
  final m = total % 12 + 1;
  final last = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, math.min(anchorDay, last));
}

/// Cobros de [r] en [from, to) a partir de su próximo cobro pendiente.
/// Solo mira hacia adelante desde `nextDue`: lo ya confirmado es un movimiento.
List<Occurrence> occurrencesBetween(Recurring r, DateTime from, DateTime to) {
  if (!r.active) return const [];
  final out = <Occurrence>[];
  var d = dateOnly(r.nextDue);
  final end = r.endDate == null ? null : dateOnly(r.endDate!);
  for (var i = 0; i < 1000 && d.isBefore(to); i++) {
    if (end != null && d.isAfter(end)) break;
    if (!d.isBefore(from)) out.add(Occurrence(r, d));
    d = nextOccurrence(d, r.frequency, r.anchorDay);
  }
  return out;
}

/// Lo que cuesta al mes (un pago anual de 120.000 pesa 10.000).
double monthlyCost(Recurring r) => r.amount * r.frequency.monthlyFactor;

/// "Hoy", "Mañana", "En 5 días", "Hace 2 días".
String dueLabel(DateTime due, DateTime today) {
  final d = dateOnly(due).difference(dateOnly(today)).inDays;
  if (d == 0) return 'Hoy';
  if (d == 1) return 'Mañana';
  if (d > 1) return 'En $d días';
  if (d == -1) return 'Ayer';
  return 'Hace ${-d} días';
}

/// Momento (a las 9:00) en que debe sonar el aviso del cobro del día [due].
DateTime reminderTime(DateTime due, int remindDays) {
  final d = addDays(dateOnly(due), -remindDays);
  return DateTime(d.year, d.month, d.day, 9);
}

/// Avisos que faltan por sonar de [r] en los próximos [horizonDays] días.
List<Occurrence> upcomingReminders(Recurring r, DateTime now, {int horizonDays = 75}) {
  if (!r.active || r.remindDays == null) return const [];
  final horizon = addDays(dateOnly(now), horizonDays);
  return occurrencesBetween(r, dateOnly(now).subtract(const Duration(days: 400)), horizon)
      .where((o) => reminderTime(o.date, r.remindDays!).isAfter(now))
      .toList();
}
