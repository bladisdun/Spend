import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'models.dart';

const _schemaVersion = 1;

Future<void> _onCreate(Database db, int v) async {
  await db.execute('''CREATE TABLE categories(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    icon TEXT NOT NULL,
    color INTEGER NOT NULL,
    type TEXT NOT NULL)''');
  await db.execute('''CREATE TABLE transactions(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    amount INTEGER NOT NULL,
    type TEXT NOT NULL,
    category_id INTEGER NOT NULL REFERENCES categories(id),
    date INTEGER NOT NULL,
    note TEXT NOT NULL DEFAULT '')''');
  await db.execute('CREATE INDEX idx_tx_date ON transactions(date)');
  await db.execute('''CREATE TABLE budgets(
    category_id INTEGER PRIMARY KEY REFERENCES categories(id),
    monthly_limit INTEGER NOT NULL)''');

  const defaults = <Category>[
    Category(name: 'Comida', icon: 'restaurant', color: 0xFFEF6C00, type: TxType.expense),
    Category(name: 'Transporte', icon: 'bus', color: 0xFF1E88E5, type: TxType.expense),
    Category(name: 'Hogar', icon: 'home', color: 0xFF6D4C41, type: TxType.expense),
    Category(name: 'Salud', icon: 'health', color: 0xFFE53935, type: TxType.expense),
    Category(name: 'Ocio', icon: 'fun', color: 0xFF8E24AA, type: TxType.expense),
    Category(name: 'Educación', icon: 'school', color: 0xFF3949AB, type: TxType.expense),
    Category(name: 'Compras', icon: 'shop', color: 0xFFD81B60, type: TxType.expense),
    Category(name: 'Otros', icon: 'other', color: 0xFF757575, type: TxType.expense),
    Category(name: 'Salario', icon: 'work', color: 0xFF43A047, type: TxType.income),
    Category(name: 'Otros ingresos', icon: 'gift', color: 0xFF00897B, type: TxType.income),
  ];
  for (final c in defaults) {
    await db.insert('categories', c.toMap());
  }
}

Future<Database> openGastosDb(String path) =>
    openDatabase(path, version: _schemaVersion, onCreate: _onCreate);

DateTime monthStart(DateTime d) => DateTime(d.year, d.month);
DateTime nextMonth(DateTime d) => DateTime(d.year, d.month + 1);

class Repo {
  final Database db;
  Repo(this.db);

  // ---- Categorías ----
  Future<List<Category>> categories() async =>
      (await db.query('categories', orderBy: 'type, id')).map(Category.fromMap).toList();

  Future<int> addCategory(Category c) => db.insert('categories', c.toMap());

  Future<void> updateCategory(Category c) =>
      db.update('categories', c.toMap(), where: 'id = ?', whereArgs: [c.id]);

  /// Devuelve false si la categoría tiene movimientos (no se borra).
  Future<bool> deleteCategory(int id) async {
    final n = Sqflite.firstIntValue(await db
        .rawQuery('SELECT COUNT(*) FROM transactions WHERE category_id = ?', [id]));
    if ((n ?? 0) > 0) return false;
    await db.delete('budgets', where: 'category_id = ?', whereArgs: [id]);
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
    return true;
  }

  // ---- Movimientos ----
  Future<List<Txn>> txnsInMonth(DateTime month) async {
    final rows = await db.query('transactions',
        where: 'date >= ? AND date < ?',
        whereArgs: [
          monthStart(month).millisecondsSinceEpoch,
          nextMonth(month).millisecondsSinceEpoch
        ],
        orderBy: 'date DESC, id DESC');
    return rows.map(Txn.fromMap).toList();
  }

  Future<int> addTxn(Txn t) => db.insert('transactions', t.toMap());

  Future<void> updateTxn(Txn t) =>
      db.update('transactions', t.toMap(), where: 'id = ?', whereArgs: [t.id]);

  Future<void> deleteTxn(int id) =>
      db.delete('transactions', where: 'id = ?', whereArgs: [id]);

  // ---- Presupuestos ----
  Future<Map<int, int>> budgets() async {
    final rows = await db.query('budgets');
    return {for (final r in rows) r['category_id'] as int: r['monthly_limit'] as int};
  }

  Future<void> setBudget(int categoryId, int? limit) async {
    if (limit == null || limit <= 0) {
      await db.delete('budgets', where: 'category_id = ?', whereArgs: [categoryId]);
    } else {
      await db.insert('budgets', {'category_id': categoryId, 'monthly_limit': limit},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ---- Resúmenes ----
  Future<Map<int, int>> spentByCategory(DateTime month) async {
    final rows = await db.rawQuery(
        '''SELECT category_id, SUM(amount) AS total FROM transactions
           WHERE type = 'expense' AND date >= ? AND date < ?
           GROUP BY category_id''',
        [monthStart(month).millisecondsSinceEpoch, nextMonth(month).millisecondsSinceEpoch]);
    return {for (final r in rows) r['category_id'] as int: r['total'] as int};
  }

  /// Totales de los [count] meses que terminan en [last] (orden cronológico).
  Future<List<MonthTotal>> lastMonths(DateTime last, int count) async {
    final out = <MonthTotal>[];
    for (var i = count - 1; i >= 0; i--) {
      final m = DateTime(last.year, last.month - i);
      final rows = await db.rawQuery(
          '''SELECT type, SUM(amount) AS total FROM transactions
             WHERE date >= ? AND date < ? GROUP BY type''',
          [m.millisecondsSinceEpoch, nextMonth(m).millisecondsSinceEpoch]);
      var inc = 0, exp = 0;
      for (final r in rows) {
        if (r['type'] == 'income') inc = r['total'] as int;
        if (r['type'] == 'expense') exp = r['total'] as int;
      }
      out.add(MonthTotal(m, inc, exp));
    }
    return out;
  }

  // ---- Respaldo ----
  Future<String> exportJson() async {
    return jsonEncode({
      'version': _schemaVersion,
      'categories': await db.query('categories'),
      'transactions': await db.query('transactions'),
      'budgets': await db.query('budgets'),
    });
  }

  /// Reemplaza TODOS los datos por los del respaldo. Lanza FormatException si es inválido.
  Future<void> importJson(String source) async {
    Object? decoded;
    try {
      decoded = jsonDecode(source);
    } catch (_) {
      throw const FormatException('El archivo no es un respaldo válido');
    }
    if (decoded is! Map ||
        decoded['categories'] is! List ||
        decoded['transactions'] is! List ||
        decoded['budgets'] is! List) {
      throw const FormatException('El archivo no es un respaldo válido');
    }
    final data = decoded;
    await db.transaction((tx) async {
      await tx.delete('budgets');
      await tx.delete('transactions');
      await tx.delete('categories');
      for (final r in data['categories'] as List) {
        await tx.insert('categories', Map<String, Object?>.from(r as Map));
      }
      for (final r in data['transactions'] as List) {
        await tx.insert('transactions', Map<String, Object?>.from(r as Map));
      }
      for (final r in data['budgets'] as List) {
        await tx.insert('budgets', Map<String, Object?>.from(r as Map));
      }
    });
  }
}
