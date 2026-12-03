import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/data/models.dart';
import 'package:gastos/data/repo.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Repo repo;
  late List<Category> cats;
  int catId(String n) => cats.firstWhere((c) => c.name == n).id!;

  setUp(() async {
    repo = Repo(await openGastosDb(inMemoryDatabasePath));
    cats = await repo.categories();
  });

  test('categorías por defecto', () {
    expect(cats.where((c) => c.type == TxType.expense).length, 8);
    expect(cats.where((c) => c.type == TxType.income).length, 2);
  });

  test('filtra por mes y calcula gasto por categoría', () async {
    final food = catId('Comida');
    await repo.addTxn(Txn(amount: 10000, type: TxType.expense, categoryId: food, date: DateTime(2026, 3, 31, 23, 59)));
    await repo.addTxn(Txn(amount: 5000, type: TxType.expense, categoryId: food, date: DateTime(2026, 4, 1)));
    await repo.addTxn(Txn(amount: 7000, type: TxType.expense, categoryId: food, date: DateTime(2026, 4, 30, 23, 59)));
    await repo.addTxn(Txn(amount: 99000, type: TxType.income, categoryId: catId('Salario'), date: DateTime(2026, 4, 15)));
    expect((await repo.txnsInMonth(DateTime(2026, 4))).length, 3);
    expect(await repo.spentByCategory(DateTime(2026, 4)), {food: 12000});
    expect(await repo.spentByCategory(DateTime(2026, 3)), {food: 10000});
  });

  test('lastMonths cruza el año y suma ingresos/gastos', () async {
    await repo.addTxn(Txn(amount: 100, type: TxType.income, categoryId: catId('Salario'), date: DateTime(2025, 12, 10)));
    await repo.addTxn(Txn(amount: 40, type: TxType.expense, categoryId: catId('Hogar'), date: DateTime(2026, 1, 5)));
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
    await repo.addTxn(Txn(amount: 1, type: TxType.expense, categoryId: c, date: DateTime.now()));
    expect(await repo.deleteCategory(c), isFalse);
    expect(await repo.deleteCategory(catId('Otros')), isTrue);
  });

  test('exportar e importar es idempotente; importar basura falla sin borrar', () async {
    await repo.addTxn(Txn(amount: 123, type: TxType.expense, categoryId: catId('Salud'), date: DateTime(2026, 5, 5), note: 'x'));
    await repo.setBudget(catId('Salud'), 999);
    final json = await repo.exportJson();
    final other = Repo(await openGastosDb(inMemoryDatabasePath));
    await other.importJson(json);
    expect(await other.exportJson(), json);

    await expectLater(repo.importJson('no es json'), throwsFormatException);
    await expectLater(repo.importJson('{"a":1}'), throwsFormatException);
    expect((await repo.txnsInMonth(DateTime(2026, 5))).length, 1);
  });
}
