// Genera capturas PNG de las pantallas con datos de ejemplo.
// Uso: SHOT_DIR=/ruta flutter test test/screenshots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/data/app_state.dart';
import 'package:gastos/data/models.dart';
import 'package:gastos/data/repo.dart';
import 'package:gastos/main.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = await File(path).readAsBytes();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  final dir = Platform.environment['SHOT_DIR'];
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  testWidgets('capturas', skip: dir == null, (tester) async {
    await initializeDateFormatting('es_CO');
    await tester.runAsync(() async {
      await _loadFont('PlusJakartaSans', 'assets/fonts/PlusJakartaSans.ttf');
      await _loadFont('MaterialIcons',
          '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    });

    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    late AppState state;
    await tester.runAsync(() async {
      final repo = Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false));
      final cats = await repo.categories();
      int id(String n) => cats.firstWhere((c) => c.name == n).id!;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 12);

      // Carteras
      final bank = (await repo.wallets()).first;
      await repo.updateWallet(Wallet(
          id: bank.id, name: 'Bancolombia', kind: WalletKind.account, icon: 'bank', color: 0xFF0B78C4));
      final bankMain = (await repo.pockets()).first.id!;
      final cdt = await repo.addPocket(Pocket(
          walletId: bank.id!, name: 'CDT 6 meses', initial: 10000000,
          maturity: today.add(const Duration(days: 118))));
      await repo.addRate(cdt, 0.11, today.subtract(const Duration(days: 62)));
      await repo.addTxn(Txn(amount: 1200000, type: TxType.income, categoryId: id('Otros ingresos'),
          pocketId: bankMain, date: today.subtract(const Duration(days: 40)), note: 'Saldo'));

      final nuMain = await repo.addWallet(const Wallet(
          name: 'Nu', kind: WalletKind.account, icon: 'phone', color: 0xFF7C3AED), initial: 850000);
      final nuWallet = (await repo.wallets()).firstWhere((w) => w.name == 'Nu');
      final viaje = await repo.addPocket(Pocket(walletId: nuWallet.id!, name: 'Cajita Viaje', initial: 3000000));
      final emerg = await repo.addPocket(Pocket(walletId: nuWallet.id!, name: 'Emergencias', initial: 5000000));
      await repo.addRate(viaje, 0.115, today.subtract(const Duration(days: 62)));
      await repo.addRate(emerg, 0.122, today.subtract(const Duration(days: 62)));
      await repo.addWallet(const Wallet(
          name: 'Efectivo', kind: WalletKind.cash, icon: 'cash', color: 0xFF16A34A), initial: 120000);
      final visa = await repo.addWallet(
          const Wallet(name: 'Visa', kind: WalletKind.credit, icon: 'card', color: 0xFF111114,
              creditLimit: 6000000, cutDay: 15, payDay: 30),
          initial: 1450000);

      Future<void> add(int amount, TxType t, String cat, DateTime d, int pocket,
              {String note = '', int? to}) =>
          repo.addTxn(Txn(amount: amount, type: t,
              categoryId: t == TxType.transfer ? null : id(cat),
              pocketId: pocket, toPocketId: to, date: d, note: note));

      await add(3200000, TxType.income, 'Salario', today.subtract(const Duration(days: 2)), nuMain, note: 'Nómina');
      await add(185000, TxType.expense, 'Comida', today, visa, note: 'Almuerzo equipo');
      await add(42000, TxType.expense, 'Transporte', today, nuMain, note: 'Taxi aeropuerto');
      await add(320000, TxType.expense, 'Hogar', today.subtract(const Duration(days: 1)), nuMain, note: 'Servicios');
      await add(500000, TxType.transfer, '', today.subtract(const Duration(days: 1)), nuMain, to: viaje, note: 'Ahorro del mes');
      await add(89900, TxType.expense, 'Ocio', today.subtract(const Duration(days: 1)), visa, note: 'Netflix + Spotify');
      await add(150000, TxType.expense, 'Salud', today.subtract(const Duration(days: 2)), nuMain);
      await add(76000, TxType.expense, 'Compras', today.subtract(const Duration(days: 2)), visa, note: 'Zapatos');
      await repo.setBudget(id('Comida'), 400000);
      await repo.setBudget(id('Hogar'), 300000);
      await repo.setBudget(id('Ocio'), 200000);

      Future<void> sub(String name, int amount, String cat, int pocket, Frequency f,
              int offsetDays, {int? remind = 2}) {
        final d = today.add(Duration(days: offsetDays));
        return repo.addRecurring(Recurring(
            name: name, amount: amount, categoryId: id(cat), pocketId: pocket, frequency: f,
            anchorDay: d.day, nextDue: DateTime(d.year, d.month, d.day), remindDays: remind));
      }
      await sub('Netflix', 44900, 'Ocio', visa, Frequency.monthly, 0);
      await sub('Spotify', 17900, 'Ocio', visa, Frequency.monthly, 2);
      await sub('Arriendo', 1200000, 'Hogar', nuMain, Frequency.monthly, 5);
      await sub('Gimnasio', 95000, 'Salud', nuMain, Frequency.monthly, -1);
      await sub('Seguro del carro', 1800000, 'Transporte', nuMain, Frequency.yearly, 20);

      for (final e in [
        ('Leche deslactosada', 2, 11000, false),
        ('Arroz', 1, 9500, false),
        ('Huevos x30', 1, 18000, false),
        ('Detergente', 1, 24000, true),
        ('Papel higiénico', 1, 21000, true),
      ]) {
        await repo.addShopping(ShoppingItem(
            name: e.$1, qty: e.$2, price: e.$3, checked: e.$4, created: DateTime.now()));
      }

      state = AppState(repo);
      await state.init();
    });

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider.value(value: state, child: const GastosApp()),
    ));
    await tester.pumpAndSettle();

    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        await File('$dir/$name.png').writeAsBytes(data!.buffer.asUint8List());
      });
    }

    Finder nav(String label) => find.byTooltip(label);

    await shot('1_inicio');
    await tester.tap(find.text('Ocultar saldo'));
    await shot('1b_inicio_oculto');
    await tester.tap(find.text('Mostrar saldo'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Por pagar este mes'));
    await shot('1c_inicio_por_pagar');
    await tester.tap(find.text('Por pagar este mes'));
    await shot('9_suscripciones');
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
    await shot('9b_suscripciones_scroll');
    await tester.tap(find.text('Registrar pago').first);
    await shot('9c_registrar_pago');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Nueva suscripción'));
    await shot('9d_nueva_suscripcion');
    for (var i = 0; i < 2; i++) {
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
    }
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 900));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ver todas'));
    await shot('2_carteras');
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -600));
    await shot('2b_carteras_scroll');
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 1200));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nuevo bolsillo').first);
    await shot('3_nuevo_bolsillo');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cajita Viaje').first);
    await shot('3b_editar_bolsillo');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Agregar cartera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar cartera'));
    await shot('3c_nueva_cartera');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.tap(nav('Resumen'));
    await shot('4_resumen');
    await tester.tap(nav('Presupuestos'));
    await shot('5_presupuestos');

    await tester.tap(nav('Compras'));
    await shot('10_compras');
    await tester.tap(find.textContaining('Registrar compra').first);
    await shot('10b_registrar_compra');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.tap(nav('Inicio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gasto').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '48500');
    await tester.tap(find.text('Transporte'));
    await shot('6_agregar');

    await tester.tap(find.text('Transferir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '250000');
    await tester.tap(find.text('Desde'));
    await shot('7_selector_cuenta');
    await tester.tap(find.text('Emergencias').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hacia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cajita Viaje').last);
    await shot('8_transferencia');
    expect(tester.takeException(), isNull);
  });
}
