import 'package:flutter/foundation.dart' show debugPrint;
import 'package:home_widget/home_widget.dart';

/// Lo que muestra el widget "Por pagar" (todo ya formateado).
class PendingWidgetData {
  final String total; // "$1.234.000"
  final String subtitle; // "3 cobros pendientes"
  final List<({String name, String amount})> rows; // hasta 3
  final String? more; // "y 2 más"
  const PendingWidgetData(this.total, this.subtitle, this.rows, this.more);
}

abstract class WidgetPublisher {
  Future<void> publishPending(PendingWidgetData data);
}

/// Guarda los textos donde los lee el widget nativo de Android y le pide redibujarse.
class HomeWidgetPublisher implements WidgetPublisher {
  @override
  Future<void> publishPending(PendingWidgetData d) async {
    try {
      await HomeWidget.saveWidgetData<String>('pending_total', d.total);
      await HomeWidget.saveWidgetData<String>('pending_subtitle', d.subtitle);
      for (var i = 0; i < 3; i++) {
        final row = i < d.rows.length ? d.rows[i] : null;
        await HomeWidget.saveWidgetData<String>('pending_name${i + 1}', row?.name);
        await HomeWidget.saveWidgetData<String>('pending_amount${i + 1}', row?.amount);
      }
      await HomeWidget.saveWidgetData<String>('pending_more', d.more);
      await HomeWidget.updateWidget(qualifiedAndroidName: 'co.edu.gastos.gastos.PendingWidget');
    } catch (e) {
      debugPrint('No se pudo actualizar el widget: $e');
    }
  }
}
