import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/data/app_state.dart';
import 'package:gastos/data/models.dart';
import 'package:gastos/data/repo.dart';
import 'package:gastos/main.dart';
import 'package:gastos/ui/shell_nav.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<AppState> _boot(WidgetTester tester) async {
  await initializeDateFormatting('es_CO');
  late AppState state;
  await tester.runAsync(() async {
    state = AppState(Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false)));
    await state.init();
  });
  shellTab.value = ShellTab.home;
  await tester.pumpWidget(ChangeNotifierProvider.value(value: state, child: const GastosApp()));
  await tester.pumpAndSettle();
  return state;
}

Future<void> _settleDb(WidgetTester tester) async {
  await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
  await tester.pumpAndSettle();
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Finder nav(String label) => find.byTooltip(label);

  testWidgets('registrar un gasto y verlo en Inicio, Resumen y Presupuestos', (tester) async {
    final state = await _boot(tester);
    expect(find.textContaining('Aún no hay movimientos este mes'), findsOneWidget);
    expect(find.text('Patrimonio total'), findsOneWidget);

    await tester.tap(find.text('Gasto'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '25000');
    await tester.tap(find.text('Comida'));
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await _settleDb(tester);

    expect(state.expense, 25000);
    expect(state.totalBalance, -25000); // sale de la cartera Principal
    expect(find.text('-\$25.000'), findsWidgets);
    expect(find.text('Diciembre 2026'), findsOneWidget);

    await tester.tap(nav('Resumen'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsWidgets);

    await tester.tap(nav('Presupuestos'));
    await tester.pumpAndSettle();
    expect(find.text('Comida'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('crear una cartera y transferirle dinero', (tester) async {
    final state = await _boot(tester);

    await tester.tap(find.text('Ver todas'));
    await tester.pumpAndSettle();
    expect(find.text('Mis carteras'), findsOneWidget);

    await tester.tap(find.byTooltip('Nueva cartera'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Nu');
    await tester.enterText(find.byType(TextField).at(1), '100000');
    await tester.tap(find.text('Guardar'));
    await _settleDb(tester);

    expect(state.wallets.map((w) => w.name), contains('Nu'));
    final nu = state.wallets.firstWhere((w) => w.name == 'Nu');
    final nuPocket = state.defaultPocketOf(nu.id!)!.id!;
    final mainPocket = state.defaultPocketOf(state.wallets.first.id!)!.id!;
    expect(state.balanceOfPocket(nuPocket), 100000);
    expect(state.totalBalance, 100000);

    await tester.tap(nav('Inicio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gasto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transferir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '40000');
    await tester.tap(find.text('Desde'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Principal').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hacia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nu').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await _settleDb(tester);

    expect(state.balanceOfPocket(mainPocket), -40000);
    expect(state.balanceOfPocket(nuPocket), 140000);
    expect(state.totalBalance, 100000); // mover dinero no cambia el patrimonio
    expect(state.expense, 0); // y no cuenta como gasto
    expect(find.text('Transferencia', skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('transferir al mismo bolsillo muestra un error', (tester) async {
    final state = await _boot(tester);
    await tester.tap(find.text('Gasto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transferir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '1000');
    await tester.tap(find.text('Hacia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Principal').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('El origen y el destino deben ser distintos'), findsOneWidget);
    expect(state.txns, isEmpty);
  });

  testWidgets('crear una suscripción vencida, registrarla desde Inicio y omitir otra', (tester) async {
    final state = await _boot(tester);
    expect(find.text('Por pagar este mes'), findsNothing);

    // Se siembra vía repo: la suscripción ya venció (esperando confirmación).
    final today = DateTime.now();
    await tester.runAsync(() async {
      final cat = state.categoriesOf(TxType.expense).first;
      await state.saveRecurring(Recurring(
        name: 'Netflix',
        amount: 30000,
        categoryId: cat.id!,
        pocketId: state.suggestedPocketId!,
        frequency: Frequency.monthly,
        anchorDay: today.day,
        nextDue: DateTime(today.year, today.month, today.day),
        remindDays: null,
      ));
    });
    await tester.pumpAndSettle();
    expect(find.text('Por pagar este mes'), findsOneWidget);
    expect(find.textContaining('Netflix'), findsWidgets);

    await tester.tap(find.byIcon(Icons.autorenew).first, warnIfMissed: false);
    await tester.ensureVisible(find.text('Por pagar este mes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Por pagar este mes'));
    await tester.pumpAndSettle();
    expect(find.text('Por confirmar'), findsOneWidget);
    await tester.tap(find.text('Registrar pago'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Registrar'));
    await _settleDb(tester);

    expect(state.expense, 30000);
    expect(state.recurrings.single.nextDue.isAfter(today), isTrue);
    expect(state.dueRecurrings, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lista de compras: agregar, poner en el carrito y registrar la compra', (tester) async {
    final state = await _boot(tester);
    await tester.tap(nav('Compras'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Escribe arriba lo que necesitas comprar'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Leche');
    await tester.tap(find.byTooltip('Agregar a la lista'));
    await _settleDb(tester);
    expect(state.shopping.single.name, 'Leche');

    await tester.tap(find.byType(Checkbox).first);
    await _settleDb(tester);
    expect(state.inCart.length, 1);

    await tester.tap(find.text('Registrar compra'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), '8500');
    await tester.tap(find.widgetWithText(FilledButton, 'Registrar'));
    await _settleDb(tester);

    expect(state.expense, 8500);
    expect(state.shopping, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cambiar de pestaña conserva el estado de cada pantalla', (tester) async {
    await _boot(tester);
    await tester.tap(nav('Compras'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Pendiente de enviar');
    await tester.tap(nav('Resumen'));
    await tester.pumpAndSettle();
    await tester.tap(nav('Compras'));
    await tester.pumpAndSettle();
    expect(find.text('Pendiente de enviar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
