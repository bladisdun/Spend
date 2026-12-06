import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/data/app_state.dart';
import 'package:gastos/data/models.dart';
import 'package:gastos/data/repo.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Future<AppState> boot() async {
    final s = AppState(Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false)));
    await s.init();
    return s;
  }

  ShoppingItem item(String n, {int qty = 1, int? price, bool checked = false}) =>
      ShoppingItem(name: n, qty: qty, price: price, checked: checked, created: DateTime.now());

  test('agregar, marcar, editar y borrar; totales separan pendiente y carrito', () async {
    final s = await boot();
    await s.saveShopping(item('Leche', price: 5000));
    await s.saveShopping(item('Arroz', qty: 2, price: 12000));
    await s.saveShopping(item('Sal'));
    expect(s.toBuy.length, 3);
    expect(s.toBuyTotal, 17000);

    await s.saveShopping(s.shopping.firstWhere((i) => i.name == 'Arroz').copyWith(checked: true));
    expect(s.toBuyTotal, 5000);
    expect(s.inCartTotal, 12000);
    expect(s.inCart.single.qty, 2);

    await s.saveShopping(s.toBuy.firstWhere((i) => i.name == 'Leche').copyWith(clearPrice: true));
    expect(s.toBuyTotal, 0);

    await s.deleteShopping(s.shopping.firstWhere((i) => i.name == 'Sal').id!);
    expect(s.shopping.map((i) => i.name), containsAll(['Leche', 'Arroz']));
    expect(s.shopping.length, 2);
  });

  test('registrar compra crea un gasto y deja en la lista solo lo no comprado', () async {
    final s = await boot();
    final cat = s.categoriesOf(TxType.expense).first.id!;
    await s.saveShopping(item('Pan', price: 4000, checked: true));
    await s.saveShopping(item('Queso', price: 9000, checked: true));
    await s.saveShopping(item('Café'));
    final before = s.expense;
    await s.checkout(amount: 13500, categoryId: cat, pocketId: s.suggestedPocketId!, note: 'Pan, Queso');
    expect(s.expense - before, 13500);
    expect(s.txns.first.note, 'Pan, Queso');
    expect(s.shopping.map((i) => i.name), ['Café']);
  });

  test('el respaldo incluye la lista y se restaura', () async {
    final a = await boot();
    await a.saveShopping(item('Huevos', qty: 3, price: 15000));
    final json = await a.repo.exportJson();
    final b = await boot();
    await b.importBackup(json);
    expect(b.shopping.single.name, 'Huevos');
    expect(b.shopping.single.qty, 3);
  });

  test('migra una base v3 sin perder datos y crea la tabla de compras', () async {
    final dir = await Directory.systemTemp.createTemp('wallet_v3');
    final path = '${dir.path}/v3.db';
    var db = await openGastosDb(path, singleInstance: false);
    final repo = Repo(db);
    await repo.addTxn(Txn(
        amount: 7000,
        type: TxType.expense,
        categoryId: (await repo.categories()).first.id,
        pocketId: (await repo.pockets()).first.id!,
        date: DateTime.now()));
    await db.execute('DROP TABLE shopping');
    await db.setVersion(3);
    await db.close();

    db = await openGastosDb(path, singleInstance: false);
    final migrated = Repo(db);
    expect(await migrated.shoppingItems(), isEmpty);
    await migrated.addShopping(item('Jabón'));
    expect((await migrated.shoppingItems()).single.name, 'Jabón');
    expect(await db.query('transactions'), hasLength(1));
    await db.close();
    await dir.delete(recursive: true);
  });
}
