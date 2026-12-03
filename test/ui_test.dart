import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/data/app_state.dart';
import 'package:gastos/data/repo.dart';
import 'package:gastos/main.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  testWidgets('registrar un gasto y verlo en Inicio, Resumen y Presupuestos', (tester) async {
    await initializeDateFormatting('es_CO');
    late AppState state;
    await tester.runAsync(() async {
      state = AppState(Repo(await openGastosDb(inMemoryDatabasePath)));
      await state.load();
    });
    await tester.pumpWidget(
        ChangeNotifierProvider.value(value: state, child: const GastosApp()));
    await tester.pumpAndSettle();
    expect(find.text('Aún no hay movimientos este mes.\nToca + para registrar el primero.'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '25000');
    await tester.tap(find.text('Comida'));
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();

    expect(state.expense, 25000);
    expect(find.text('-\$25.000'), findsOneWidget);
    expect(find.text('Diciembre 2026'), findsOneWidget);

    await tester.tap(find.text('Resumen'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsNothing); // formato "monto · 100%"
    expect(find.textContaining('100%'), findsOneWidget);

    await tester.tap(find.text('Presupuestos'));
    await tester.pumpAndSettle();
    expect(find.text('Comida'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
