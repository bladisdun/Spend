import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/data/models.dart';
import 'package:gastos/data/repo.dart';
import 'package:gastos/data/yield.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Repo repo;
  late List<Category> cats;
  late int pid; // bolsillo "Disponible" de la cartera Principal
  int catId(String n) => cats.firstWhere((c) => c.name == n).id!;

  Txn tx(int amount, TxType t, String cat, DateTime d, {String note = '', int? pocket, int? to}) =>
      Txn(
          amount: amount,
          type: t,
          categoryId: t == TxType.transfer ? null : catId(cat),
          pocketId: pocket ?? pid,
          toPocketId: to,
          date: d,
          note: note);

  setUp(() async {
    repo = Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false));
    cats = await repo.categories();
    pid = (await repo.pockets()).first.id!;
  });

  group('categorías y movimientos', () {
    test('categorías por defecto y cartera Principal', () async {
      expect(cats.where((c) => c.type == TxType.expense).length, 8);
      expect(cats.where((c) => c.type == TxType.income).length, 2);
      final w = await repo.wallets();
      expect(w.single.name, 'Principal');
      expect((await repo.pockets()).single.isDefault, isTrue);
    });

    test('filtra por mes y calcula gasto por categoría', () async {
      final food = catId('Comida');
      await repo.addTxn(tx(10000, TxType.expense, 'Comida', DateTime(2026, 3, 31, 23, 59)));
      await repo.addTxn(tx(5000, TxType.expense, 'Comida', DateTime(2026, 4, 1)));
      await repo.addTxn(tx(7000, TxType.expense, 'Comida', DateTime(2026, 4, 30, 23, 59)));
      await repo.addTxn(tx(99000, TxType.income, 'Salario', DateTime(2026, 4, 15)));
      expect((await repo.txnsInMonth(DateTime(2026, 4))).length, 3);
      expect(await repo.spentByCategory(DateTime(2026, 4)), {food: 12000});
      expect(await repo.spentByCategory(DateTime(2026, 3)), {food: 10000});
    });

    test('lastMonths cruza el año; transferencias no cuentan', () async {
      final other = await repo.addPocket(Pocket(walletId: (await repo.wallets()).first.id!, name: 'Cajita'));
      await repo.addTxn(tx(100, TxType.income, 'Salario', DateTime(2025, 12, 10)));
      await repo.addTxn(tx(40, TxType.expense, 'Hogar', DateTime(2026, 1, 5)));
      await repo.addTxn(tx(70, TxType.transfer, '', DateTime(2026, 1, 6), to: other));
      final h = await repo.lastMonths(DateTime(2026, 2), 3);
      expect(h.map((m) => m.month), [DateTime(2025, 12), DateTime(2026, 1), DateTime(2026, 2)]);
      expect([h[0].income, h[0].expense], [100, 0]);
      expect([h[1].income, h[1].expense], [0, 40]);
      expect([h[2].income, h[2].expense], [0, 0]);
    });

    test('presupuesto: crear, reemplazar y quitar', () async {
      final c = catId('Ocio');
      await repo.setBudget(c, 50000);
      await repo.setBudget(c, 80000);
      expect(await repo.budgets(), {c: 80000});
      await repo.setBudget(c, 0);
      expect(await repo.budgets(), isEmpty);
    });

    test('no borra categorías con movimientos', () async {
      final c = catId('Comida');
      await repo.addTxn(tx(1, TxType.expense, 'Comida', DateTime.now()));
      expect(await repo.deleteCategory(c), isFalse);
      expect(await repo.deleteCategory(catId('Otros')), isTrue);
    });
  });

  group('carteras', () {
    test('saldos: inicial, ingresos, gastos y transferencias', () async {
      final wid = (await repo.wallets()).first.id!;
      final cajita = await repo.addPocket(Pocket(walletId: wid, name: 'Viaje', initial: 500));
      await repo.addTxn(tx(1000, TxType.income, 'Salario', DateTime(2026, 1, 1)));
      await repo.addTxn(tx(300, TxType.expense, 'Comida', DateTime(2026, 1, 2)));
      await repo.addTxn(tx(400, TxType.transfer, '', DateTime(2026, 1, 3), to: cajita));
      final b = await repo.balances();
      expect(b[pid], 300); // 1000 - 300 - 400
      expect(b[cajita], 900); // 500 + 400
    });

    test('tarjeta de crédito: la deuda es saldo negativo y pagarla es una transferencia', () async {
      final card = await repo.addWallet(
          const Wallet(name: 'Visa', kind: WalletKind.credit, icon: 'card', color: 0xFF000000, creditLimit: 5000000),
          initial: 200000);
      expect((await repo.balances())[card], -200000);
      await repo.addTxn(tx(50000, TxType.expense, 'Compras', DateTime(2026, 2, 1), pocket: card));
      expect((await repo.balances())[card], -250000);
      await repo.addTxn(tx(250000, TxType.income, 'Salario', DateTime(2026, 2, 2))); // entra a Principal
      await repo.addTxn(tx(250000, TxType.transfer, '', DateTime(2026, 2, 3), to: card));
      final b = await repo.balances();
      expect(b[card], 0);
      expect(b[pid], 0);
    });

    test('no borra bolsillos ni carteras con movimientos, ni el bolsillo por defecto', () async {
      final wid = (await repo.wallets()).first.id!;
      final extra = await repo.addPocket(Pocket(walletId: wid, name: 'Extra'));
      expect(await repo.deletePocket(pid), isFalse);
      await repo.addTxn(tx(1, TxType.expense, 'Comida', DateTime.now(), pocket: extra));
      expect(await repo.deletePocket(extra), isFalse);
      expect(await repo.deleteWallet(wid), isFalse);

      final empty = await repo.addWallet(
          const Wallet(name: 'Vacía', kind: WalletKind.cash, icon: 'cash', color: 0xFF000000));
      final w = (await repo.wallets()).firstWhere((x) => x.name == 'Vacía');
      expect(empty, isNonZero);
      expect(await repo.deleteWallet(w.id!), isTrue);
    });
  });

  group('rendimientos', () {
    test('tasa diaria: 10 % E.A. durante 365 días capitaliza a 10 %', () {
      final ys = computeYields(
        startBalance: 1000000,
        from: DateTime(2026, 1, 1),
        to: DateTime(2026, 12, 31),
        effects: {},
        rateAt: (_) => 0.10,
      );
      expect(ys.length, 365);
      final total = ys.fold<double>(0, (a, y) => a + y.amount);
      expect(total, closeTo(100000, 1));
    });

    test('un movimiento afecta desde el día siguiente; sin saldo no hay rendimiento', () {
      final ys = computeYields(
        startBalance: 0,
        from: DateTime(2026, 1, 1),
        to: DateTime(2026, 1, 3),
        effects: {DateTime(2026, 1, 1): 1000000},
        rateAt: (_) => 0.12,
      );
      expect(ys.map((y) => y.day), [DateTime(2026, 1, 2), DateTime(2026, 1, 3)]);
      expect(ys.first.amount, closeTo(1000000 * (math.pow(1.12, 1 / 365) - 1), 1e-6));
    });

    test('cambio de tasa: cada día usa la tasa vigente', () {
      final list = [
        RateEntry(pocketId: 1, rate: 0.10, from: DateTime(2026, 1, 1)),
        RateEntry(pocketId: 1, rate: 0.05, from: DateTime(2026, 6, 1)),
      ];
      expect(rateOn(list, DateTime(2025, 12, 31)), isNull);
      expect(rateOn(list, DateTime(2026, 5, 31)), 0.10);
      expect(rateOn(list, DateTime(2026, 6, 1)), 0.05);
    });

    test('accrueYields guarda hasta ayer, es idempotente y capitaliza', () async {
      final wid = (await repo.wallets()).first.id!;
      final cajita = await repo.addPocket(Pocket(walletId: wid, name: 'Cajita', initial: 1000000));
      await repo.addRate(cajita, 0.10, DateTime(2026, 1, 1));

      final n1 = await repo.accrueYields(DateTime(2026, 1, 11)); // 1–10 ene
      expect(n1, 10);
      expect(await repo.accrueYields(DateTime(2026, 1, 11)), 0);
      expect(await repo.accrueYields(DateTime(2026, 1, 12)), 1);

      final expected = 1000000 * (math.pow(1.10, 11 / 365) - 1);
      expect((await repo.yieldTotals())[cajita], closeTo(expected, 0.01));
      expect((await repo.balances())[cajita]!, closeTo(1000000 + expected, 0.01));
    });

    test('con cambio de tasa: lo ya calculado no se recalcula', () async {
      final wid = (await repo.wallets()).first.id!;
      final c = await repo.addPocket(Pocket(walletId: wid, name: 'Cajita', initial: 1000000));
      await repo.addRate(c, 0.10, DateTime(2026, 1, 1));
      await repo.accrueYields(DateTime(2026, 1, 6)); // 5 días al 10 %
      final before = (await repo.yieldTotals())[c]!;
      await repo.addRate(c, 0.05, DateTime(2026, 1, 6));
      await repo.accrueYields(DateTime(2026, 1, 8)); // 6 y 7 ene al 5 %
      final after = (await repo.yieldTotals())[c]!;
      final bal5 = 1000000 + before;
      final d6 = bal5 * (math.pow(1.05, 1 / 365) - 1);
      final d7 = (bal5 + d6) * (math.pow(1.05, 1 / 365) - 1);
      expect(after - before, closeTo(d6 + d7, 0.01));
    });

    test('un CDT deja de rendir al vencer', () async {
      final wid = (await repo.wallets()).first.id!;
      final cdt = await repo.addPocket(Pocket(
          walletId: wid, name: 'CDT', initial: 2000000, maturity: DateTime(2026, 1, 10)));
      await repo.addRate(cdt, 0.12, DateTime(2026, 1, 1));
      await repo.accrueYields(DateTime(2026, 3, 1));
      final ys = await repo.db.query('yields', where: 'pocket_id = ?', whereArgs: [cdt]);
      expect(ys.length, 10); // 1 al 10 de enero
    });

    test('los rendimientos cuentan como ingreso del mes', () async {
      final wid = (await repo.wallets()).first.id!;
      final c = await repo.addPocket(Pocket(walletId: wid, name: 'Cajita', initial: 1000000));
      await repo.addRate(c, 0.10, DateTime(2026, 1, 1));
      await repo.accrueYields(DateTime(2026, 2, 1));
      final h = await repo.lastMonths(DateTime(2026, 1), 1);
      expect(h.single.income, closeTo(1000000 * (math.pow(1.10, 31 / 365) - 1), 1));
    });
  });

  group('respaldo y migración', () {
    test('exportar e importar es idempotente; importar basura falla sin borrar', () async {
      final wid = (await repo.wallets()).first.id!;
      final c = await repo.addPocket(Pocket(walletId: wid, name: 'Cajita', initial: 10));
      await repo.addRate(c, 0.09, DateTime(2026, 5, 1));
      await repo.accrueYields(DateTime(2026, 5, 10));
      await repo.addTxn(tx(123, TxType.expense, 'Salud', DateTime(2026, 5, 5), note: 'x'));
      await repo.setBudget(catId('Salud'), 999);
      final json = await repo.exportJson();
      final other = Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false));
      await other.importJson(json);
      expect(await other.exportJson(), json);

      await expectLater(repo.importJson('no es json'), throwsFormatException);
      await expectLater(repo.importJson('{"a":1}'), throwsFormatException);
      expect((await repo.txnsInMonth(DateTime(2026, 5))).length, 1);
    });

    test('acepta un respaldo de la versión 1 (sin carteras)', () async {
      const v1 = '''{"version":1,
        "categories":[{"id":1,"name":"Comida","icon":"restaurant","color":4293848814,"type":"expense"}],
        "transactions":[{"id":1,"amount":5000,"type":"expense","category_id":1,"date":1780000000000,"note":"a"}],
        "budgets":[]}''';
      await repo.importJson(v1);
      final ps = await repo.pockets();
      expect(ps.length, 1);
      final t = (await repo.db.query('transactions')).single;
      expect(t['pocket_id'], ps.single.id);
      expect((await repo.balances())[ps.single.id], -5000);
    });

    test('migra una base v1 existente conservando todos los movimientos', () async {
      final dir = await Directory.systemTemp.createTemp('gastos_mig');
      final path = '${dir.path}/v1.db';
      final old = await openDatabase(path, version: 1, onCreate: (db, _) async {
        await db.execute(
            'CREATE TABLE categories(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, icon TEXT NOT NULL, color INTEGER NOT NULL, type TEXT NOT NULL)');
        await db.execute(
            "CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, amount INTEGER NOT NULL, type TEXT NOT NULL, category_id INTEGER NOT NULL, date INTEGER NOT NULL, note TEXT NOT NULL DEFAULT '')");
        await db.execute(
            'CREATE TABLE budgets(category_id INTEGER PRIMARY KEY, monthly_limit INTEGER NOT NULL)');
        await db.insert('categories', {'name': 'Comida', 'icon': 'restaurant', 'color': 1, 'type': 'expense'});
        await db.insert('categories', {'name': 'Salario', 'icon': 'work', 'color': 2, 'type': 'income'});
        await db.insert('transactions', {'amount': 100, 'type': 'income', 'category_id': 2, 'date': 1780000000000, 'note': 'n'});
        await db.insert('transactions', {'amount': 30, 'type': 'expense', 'category_id': 1, 'date': 1780000100000, 'note': ''});
        await db.insert('budgets', {'category_id': 1, 'monthly_limit': 500});
      });
      await old.close();

      final migrated = Repo(await openGastosDb(path));
      final ts = await migrated.db.query('transactions', orderBy: 'id');
      expect(ts.length, 2);
      final ps = await migrated.pockets();
      expect(ps.single.name, 'Disponible');
      expect(ts.every((t) => t['pocket_id'] == ps.single.id), isTrue);
      expect((await migrated.balances())[ps.single.id], 70);
      expect(await migrated.budgets(), {1: 500});
      expect((await migrated.wallets()).single.name, 'Principal');
      await dir.delete(recursive: true);
    });
  });
}
