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
      final repo = Repo(await openGastosDb(inMemoryDatabasePath));
      final cats = await repo.categories();
      int id(String n) => cats.firstWhere((c) => c.name == n).id!;
      final now = DateTime.now();
      Future<void> add(int amount, TxType t, String cat, DateTime d, [String note = '']) =>
          repo.addTxn(Txn(amount: amount, type: t, categoryId: id(cat), date: d, note: note));
      final today = DateTime(now.year, now.month, now.day, 12);
      await add(3200000, TxType.income, 'Salario', today.subtract(const Duration(days: 2)), 'Nómina');
      await add(185000, TxType.expense, 'Comida', today, 'Almuerzo equipo');
      await add(42000, TxType.expense, 'Transporte', today, 'Taxi aeropuerto');
      await add(320000, TxType.expense, 'Hogar', today.subtract(const Duration(days: 1)), 'Servicios');
      await add(89900, TxType.expense, 'Ocio', today.subtract(const Duration(days: 1)), 'Netflix + Spotify');
      await add(150000, TxType.expense, 'Salud', today.subtract(const Duration(days: 2)));
      await add(76000, TxType.expense, 'Compras', today.subtract(const Duration(days: 2)), 'Zapatos');
      await add(54000, TxType.expense, 'Educación', today.subtract(const Duration(days: 2)));
      for (var m = 1; m <= 5; m++) {
        final d = DateTime(now.year, now.month - m, 10);
        await add(3000000 + m * 90000, TxType.income, 'Salario', d);
        await add(1200000 + (m % 3) * 380000, TxType.expense, 'Hogar', d);
        await add(300000 + m * 40000, TxType.expense, 'Comida', d);
      }
      await repo.setBudget(id('Comida'), 400000);
      await repo.setBudget(id('Hogar'), 300000);
      await repo.setBudget(id('Ocio'), 200000);
      state = AppState(repo);
      await state.load();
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

    await shot('1_inicio');
    await tester.tap(find.text('Ocultar saldo'));
    await shot('1b_inicio_oculto');
    await tester.tap(find.text('Mostrar saldo'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Resumen'));
    await shot('2_resumen');
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -700));
    await shot('2b_resumen_scroll');

    await tester.tap(find.text('Presupuestos'));
    await shot('3_presupuestos');

    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gasto').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '48500');
    await tester.tap(find.text('Transporte'));
    await shot('4_agregar');
    expect(tester.takeException(), isNull);
  });
}
