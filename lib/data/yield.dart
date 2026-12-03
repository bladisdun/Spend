import 'dart:math' as math;

import 'models.dart';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Tasa diaria equivalente a una tasa efectiva anual: (1 + EA)^(1/365) - 1.
double dailyRate(double ea) => math.pow(1 + ea, 1 / 365).toDouble() - 1;

/// Tasa vigente en [day] según el historial [sortedAsc] (ordenado por fecha). Null si aún no hay.
double? rateOn(List<RateEntry> sortedAsc, DateTime day) {
  double? r;
  final d = dateOnly(day);
  for (final e in sortedAsc) {
    if (dateOnly(e.from).isAfter(d)) break;
    r = e.rate;
  }
  return r;
}

class DailyYield {
  final DateTime day;
  final double amount;
  const DailyYield(this.day, this.amount);
}

/// Calcula el rendimiento de cada día entre [from] y [to] (ambos inclusive).
///
/// El interés del día se calcula sobre el saldo al empezar ese día (con lo ya
/// rendido capitalizado). Los movimientos del día [effects] afectan desde el día
/// siguiente. No hay rendimiento si el saldo es cero o negativo, ni si no hay tasa.
List<DailyYield> computeYields({
  required double startBalance,
  required DateTime from,
  required DateTime to,
  required Map<DateTime, double> effects,
  required double? Function(DateTime day) rateAt,
}) {
  final out = <DailyYield>[];
  var balance = startBalance;
  for (var day = dateOnly(from); !day.isAfter(to); day = addDays(day, 1)) {
    final rate = rateAt(day);
    if (rate != null && rate > 0 && balance > 0) {
      final y = balance * dailyRate(rate);
      out.add(DailyYield(day, y));
      balance += y;
    }
    balance += effects[day] ?? 0;
  }
  return out;
}
