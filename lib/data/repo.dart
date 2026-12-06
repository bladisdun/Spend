import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'recurring.dart';
import 'yield.dart';

const schemaVersion = 4;

const _incomeSign = "CASE type WHEN 'income' THEN amount ELSE -amount END";

Future<void> _createWalletTables(DatabaseExecutor db) async {
  await db.execute('''CREATE TABLE wallets(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    kind TEXT NOT NULL,
    icon TEXT NOT NULL,
    color INTEGER NOT NULL,
    credit_limit INTEGER,
    cut_day INTEGER,
    pay_day INTEGER)''');
  await db.execute('''CREATE TABLE pockets(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    wallet_id INTEGER NOT NULL REFERENCES wallets(id),
    name TEXT NOT NULL,
    is_default INTEGER NOT NULL DEFAULT 0,
    initial INTEGER NOT NULL DEFAULT 0,
    maturity INTEGER,
    accrued_until INTEGER)''');
  await db.execute('''CREATE TABLE rates(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    pocket_id INTEGER NOT NULL REFERENCES pockets(id),
    rate_ea REAL NOT NULL,
    from_date INTEGER NOT NULL)''');
  await db.execute('''CREATE TABLE yields(
    pocket_id INTEGER NOT NULL REFERENCES pockets(id),
    day INTEGER NOT NULL,
    amount REAL NOT NULL,
    PRIMARY KEY(pocket_id, day))''');
}

Future<void> _createShoppingTable(DatabaseExecutor db) async {
  await db.execute('''CREATE TABLE shopping(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    qty INTEGER NOT NULL DEFAULT 1,
    price INTEGER,
    checked INTEGER NOT NULL DEFAULT 0,
    created INTEGER NOT NULL)''');
}

Future<void> _createRecurringTable(DatabaseExecutor db) async {
  await db.execute('''CREATE TABLE recurring(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    amount INTEGER NOT NULL,
    category_id INTEGER NOT NULL REFERENCES categories(id),
    pocket_id INTEGER NOT NULL REFERENCES pockets(id),
    frequency TEXT NOT NULL,
    anchor_day INTEGER NOT NULL,
    next_due INTEGER NOT NULL,
    end_date INTEGER,
    remind_days INTEGER,
    active INTEGER NOT NULL DEFAULT 1)''');
}

Future<void> _createTransactionsTable(DatabaseExecutor db, String name) async {
  await db.execute('''CREATE TABLE $name(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    amount INTEGER NOT NULL,
    type TEXT NOT NULL,
    category_id INTEGER REFERENCES categories(id),
    pocket_id INTEGER NOT NULL REFERENCES pockets(id),
    to_pocket_id INTEGER REFERENCES pockets(id),
    date INTEGER NOT NULL,
    note TEXT NOT NULL DEFAULT '',
    recurring_id INTEGER REFERENCES recurring(id))''');
}

/// Crea una cartera con su bolsillo por defecto. Devuelve el id del bolsillo.
Future<int> _insertWalletWithDefaultPocket(
    DatabaseExecutor db, Wallet w, int initial) async {
  final wid = await db.insert('wallets', w.toMap()..remove('id'));
  return db.insert(
      'pockets',
      Pocket(
        walletId: wid,
        name: w.isCredit ? 'Saldo' : 'Disponible',
        isDefault: true,
        initial: initial,
      ).toMap()
        ..remove('id'));
}

const _principal = Wallet(
    name: 'Principal', kind: WalletKind.account, icon: 'bank', color: 0xFF0B78C4);

Future<void> _onCreate(Database db, int v) async {
  await db.execute('''CREATE TABLE categories(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    icon TEXT NOT NULL,
    color INTEGER NOT NULL,
    type TEXT NOT NULL)''');
  await _createWalletTables(db);
  await _createRecurringTable(db);
  await _createShoppingTable(db);
  await _createTransactionsTable(db, 'transactions');
  await db.execute('CREATE INDEX idx_tx_date ON transactions(date)');
  await db.execute('''CREATE TABLE budgets(
    category_id INTEGER PRIMARY KEY REFERENCES categories(id),
    monthly_limit INTEGER NOT NULL)''');

  const defaults = <Category>[
    Category(name: 'Comida', icon: 'restaurant', color: 0xFFEF6C00, type: TxType.expense),
    Category(name: 'Transporte', icon: 'bus', color: 0xFF1E88E5, type: TxType.expense),
    Category(name: 'Hogar', icon: 'home', color: 0xFF00897B, type: TxType.expense),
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
  await _insertWalletWithDefaultPocket(db, _principal, 0);
}

/// v1 -> v2: carteras y bolsillos. Los movimientos existentes pasan a "Principal".
Future<void> _onUpgrade(Database db, int from, int to) async {
  if (from < 2) {
    await _createWalletTables(db);
    final pid = await _insertWalletWithDefaultPocket(db, _principal, 0);
    await _createTransactionsTable(db, 'transactions_v2');
    await db.execute('''INSERT INTO transactions_v2
        (id, amount, type, category_id, pocket_id, to_pocket_id, date, note)
        SELECT id, amount, type, category_id, ?, NULL, date, note FROM transactions''',
        [pid]);
    await db.execute('DROP TABLE transactions');
    await db.execute('ALTER TABLE transactions_v2 RENAME TO transactions');
    await db.execute('CREATE INDEX idx_tx_date ON transactions(date)');
  }
  if (from < 3) {
    await _createRecurringTable(db);
    // Si venía de v1 la tabla ya se recreó con esta columna.
    final cols = await db.rawQuery('PRAGMA table_info(transactions)');
    if (!cols.any((c) => c['name'] == 'recurring_id')) {
      await db.execute('ALTER TABLE transactions ADD COLUMN recurring_id INTEGER');
    }
  }
  if (from < 4) {
    await _createShoppingTable(db);
  }
}

Future<Database> openGastosDb(String path, {bool singleInstance = true}) => openDatabase(path,
    version: schemaVersion,
    onCreate: _onCreate,
    onUpgrade: _onUpgrade,
    singleInstance: singleInstance);

DateTime monthStart(DateTime d) => DateTime(d.year, d.month);
DateTime nextMonth(DateTime d) => DateTime(d.year, d.month + 1);

class Repo {
  final Database db;
  Repo(this.db);

  int _ms(DateTime d) => d.millisecondsSinceEpoch;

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
    final r = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM recurring WHERE category_id = ?', [id]));
    if ((n ?? 0) > 0 || (r ?? 0) > 0) return false;
    await db.delete('budgets', where: 'category_id = ?', whereArgs: [id]);
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
    return true;
  }

  // ---- Carteras y bolsillos ----
  Future<List<Wallet>> wallets() async =>
      (await db.query('wallets', orderBy: 'id')).map(Wallet.fromMap).toList();

  Future<List<Pocket>> pockets() async =>
      (await db.query('pockets', orderBy: 'wallet_id, is_default DESC, id'))
          .map(Pocket.fromMap)
          .toList();

  Future<List<RateEntry>> rates() async =>
      (await db.query('rates', orderBy: 'pocket_id, from_date, id'))
          .map(RateEntry.fromMap)
          .toList();

  /// Crea la cartera y su bolsillo por defecto. [initial] es el saldo (o, en
  /// tarjetas, la deuda como número positivo). Devuelve el id del bolsillo.
  Future<int> addWallet(Wallet w, {int initial = 0}) =>
      _insertWalletWithDefaultPocket(db, w, w.isCredit ? -initial.abs() : initial);

  Future<void> updateWallet(Wallet w) =>
      db.update('wallets', w.toMap(), where: 'id = ?', whereArgs: [w.id]);

  Future<bool> _pocketHasTxns(int pocketId) async {
    final n = Sqflite.firstIntValue(await db.rawQuery(
        'SELECT COUNT(*) FROM transactions WHERE pocket_id = ? OR to_pocket_id = ?',
        [pocketId, pocketId]));
    final r = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM recurring WHERE pocket_id = ?', [pocketId]));
    return (n ?? 0) > 0 || (r ?? 0) > 0;
  }

  /// False si algún bolsillo de la cartera tiene movimientos.
  Future<bool> deleteWallet(int id) async {
    final ps = await db.query('pockets', columns: ['id'], where: 'wallet_id = ?', whereArgs: [id]);
    for (final p in ps) {
      if (await _pocketHasTxns(p['id'] as int)) return false;
    }
    await db.transaction((tx) async {
      for (final p in ps) {
        final pid = p['id'] as int;
        await tx.delete('rates', where: 'pocket_id = ?', whereArgs: [pid]);
        await tx.delete('yields', where: 'pocket_id = ?', whereArgs: [pid]);
      }
      await tx.delete('pockets', where: 'wallet_id = ?', whereArgs: [id]);
      await tx.delete('wallets', where: 'id = ?', whereArgs: [id]);
    });
    return true;
  }

  Future<int> addPocket(Pocket p) => db.insert('pockets', p.toMap()..remove('id'));

  Future<void> updatePocket(Pocket p) =>
      db.update('pockets', p.toMap(), where: 'id = ?', whereArgs: [p.id]);

  /// False si es el bolsillo por defecto o tiene movimientos.
  Future<bool> deletePocket(int id) async {
    final row = await db.query('pockets', where: 'id = ?', whereArgs: [id]);
    if (row.isEmpty || (row.first['is_default'] as int) == 1) return false;
    if (await _pocketHasTxns(id)) return false;
    await db.transaction((tx) async {
      await tx.delete('rates', where: 'pocket_id = ?', whereArgs: [id]);
      await tx.delete('yields', where: 'pocket_id = ?', whereArgs: [id]);
      await tx.delete('pockets', where: 'id = ?', whereArgs: [id]);
    });
    return true;
  }

  /// Registra una tasa efectiva anual (fracción) vigente desde [from].
  /// Si ya hay una para ese mismo día, la reemplaza.
  Future<void> addRate(int pocketId, double rate, DateTime from) async {
    final day = dateOnly(from);
    await db.delete('rates',
        where: 'pocket_id = ? AND from_date = ?', whereArgs: [pocketId, _ms(day)]);
    await db.insert('rates', RateEntry(pocketId: pocketId, rate: rate, from: day).toMap()..remove('id'));
  }

  // ---- Saldos ----
  /// Saldo de cada bolsillo: inicial + ingresos - gastos ± transferencias + rendimientos.
  Future<Map<int, double>> balances() async {
    final out = <int, double>{};
    for (final r in await db.query('pockets', columns: ['id', 'initial'])) {
      out[r['id'] as int] = (r['initial'] as int).toDouble();
    }
    void add(List<Map<String, Object?>> rows) {
      for (final r in rows) {
        final id = r['k'] as int?;
        if (id == null) continue;
        out[id] = (out[id] ?? 0) + (r['t'] as num).toDouble();
      }
    }

    add(await db.rawQuery(
        'SELECT pocket_id AS k, SUM($_incomeSign) AS t FROM transactions GROUP BY pocket_id'));
    add(await db.rawQuery(
        "SELECT to_pocket_id AS k, SUM(amount) AS t FROM transactions WHERE type = 'transfer' GROUP BY to_pocket_id"));
    add(await db.rawQuery('SELECT pocket_id AS k, SUM(amount) AS t FROM yields GROUP BY pocket_id'));
    return out;
  }

  // ---- Movimientos ----
  Future<List<Txn>> txnsInMonth(DateTime month) async {
    final rows = await db.query('transactions',
        where: 'date >= ? AND date < ?',
        whereArgs: [_ms(monthStart(month)), _ms(nextMonth(month))],
        orderBy: 'date DESC, id DESC');
    return rows.map(Txn.fromMap).toList();
  }

  Future<int> addTxn(Txn t) => db.insert('transactions', t.toMap());

  Future<void> updateTxn(Txn t) =>
      db.update('transactions', t.toMap(), where: 'id = ?', whereArgs: [t.id]);

  Future<void> deleteTxn(int id) =>
      db.delete('transactions', where: 'id = ?', whereArgs: [id]);

  // ---- Recurrentes y suscripciones ----
  // ---- Lista de compras ----
  Future<List<ShoppingItem>> shoppingItems() async =>
      (await db.query('shopping', orderBy: 'checked, id')).map(ShoppingItem.fromMap).toList();

  Future<int> addShopping(ShoppingItem i) => db.insert('shopping', i.toMap()..remove('id'));

  Future<void> updateShopping(ShoppingItem i) =>
      db.update('shopping', i.toMap(), where: 'id = ?', whereArgs: [i.id]);

  Future<void> deleteShopping(int id) => db.delete('shopping', where: 'id = ?', whereArgs: [id]);

  Future<void> clearShopping({bool onlyChecked = false}) =>
      db.delete('shopping', where: onlyChecked ? 'checked = 1' : null);

  /// Registra la compra como un gasto y quita del listado lo que estaba en el carrito.
  Future<void> checkoutShopping(Txn expense) async {
    await db.transaction((tx) async {
      await tx.insert('transactions', expense.toMap()..remove('id'));
      await tx.delete('shopping', where: 'checked = 1');
    });
  }

  Future<List<Recurring>> recurrings() async =>
      (await db.query('recurring', orderBy: 'next_due, id')).map(Recurring.fromMap).toList();

  Future<int> addRecurring(Recurring r) => db.insert('recurring', r.toMap()..remove('id'));

  Future<void> updateRecurring(Recurring r) =>
      db.update('recurring', r.toMap(), where: 'id = ?', whereArgs: [r.id]);

  /// Borra la suscripción; los gastos ya registrados se conservan sin enlace.
  Future<void> deleteRecurring(int id) async {
    await db.transaction((tx) async {
      await tx.update('transactions', {'recurring_id': null},
          where: 'recurring_id = ?', whereArgs: [id]);
      await tx.delete('recurring', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> _advance(DatabaseExecutor tx, Recurring r) async {
    final next = nextOccurrence(r.nextDue, r.frequency, r.anchorDay);
    final finished = r.endDate != null && dateOnly(next).isAfter(dateOnly(r.endDate!));
    await tx.update(
        'recurring', {'next_due': _ms(next), if (finished) 'active': 0},
        where: 'id = ?', whereArgs: [r.id]);
  }

  /// Confirma el cobro pendiente: crea el gasto y pasa al siguiente cobro.
  /// [amount] y [date] pueden diferir de lo previsto (montos variables).
  Future<int> confirmRecurring(Recurring r, {int? amount, DateTime? date, int? pocketId}) async {
    return db.transaction((tx) async {
      final id = await tx.insert(
          'transactions',
          Txn(
            amount: amount ?? r.amount,
            type: TxType.expense,
            categoryId: r.categoryId,
            pocketId: pocketId ?? r.pocketId,
            date: date ?? DateTime(r.nextDue.year, r.nextDue.month, r.nextDue.day, 12),
            note: r.name,
            recurringId: r.id,
          ).toMap()
            ..remove('id'));
      await _advance(tx, r);
      return id;
    });
  }

  /// Salta el cobro pendiente sin registrar ningún gasto.
  Future<void> skipRecurring(Recurring r) => db.transaction((tx) => _advance(tx, r));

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
        [_ms(monthStart(month)), _ms(nextMonth(month))]);
    return {for (final r in rows) r['category_id'] as int: r['total'] as int};
  }

  /// Rendimientos acumulados en [from, to) (suma de todos los bolsillos).
  Future<double> yieldBetween(DateTime from, DateTime to) async {
    final r = await db.rawQuery(
        'SELECT SUM(amount) AS t FROM yields WHERE day >= ? AND day < ?', [_ms(from), _ms(to)]);
    return (r.first['t'] as num?)?.toDouble() ?? 0;
  }

  /// Rendimiento acumulado de siempre, por bolsillo.
  Future<Map<int, double>> yieldTotals() async {
    final rows = await db.rawQuery('SELECT pocket_id AS k, SUM(amount) AS t FROM yields GROUP BY pocket_id');
    return {for (final r in rows) r['k'] as int: (r['t'] as num).toDouble()};
  }

  /// Totales de los [count] meses que terminan en [last] (orden cronológico).
  /// Las transferencias no cuentan; los rendimientos cuentan como ingreso.
  Future<List<MonthTotal>> lastMonths(DateTime last, int count) async {
    final out = <MonthTotal>[];
    for (var i = count - 1; i >= 0; i--) {
      final m = DateTime(last.year, last.month - i);
      final rows = await db.rawQuery(
          '''SELECT type, SUM(amount) AS total FROM transactions
             WHERE date >= ? AND date < ? GROUP BY type''',
          [_ms(m), _ms(nextMonth(m))]);
      var inc = 0, exp = 0;
      for (final r in rows) {
        if (r['type'] == 'income') inc = r['total'] as int;
        if (r['type'] == 'expense') exp = r['total'] as int;
      }
      inc += (await yieldBetween(m, nextMonth(m))).round();
      out.add(MonthTotal(m, inc, exp));
    }
    return out;
  }

  // ---- Rendimientos ----
  Future<double> _balanceBefore(int pid, DateTime day) async {
    final ms = _ms(day);
    Future<double> one(String sql, List<Object?> args) async =>
        (((await db.rawQuery(sql, args)).first['t']) as num?)?.toDouble() ?? 0;
    final init = Sqflite.firstIntValue(
            await db.rawQuery('SELECT initial FROM pockets WHERE id = ?', [pid])) ??
        0;
    final a = await one(
        'SELECT SUM($_incomeSign) AS t FROM transactions WHERE pocket_id = ? AND date < ?',
        [pid, ms]);
    final b = await one(
        "SELECT SUM(amount) AS t FROM transactions WHERE to_pocket_id = ? AND type = 'transfer' AND date < ?",
        [pid, ms]);
    final c = await one('SELECT SUM(amount) AS t FROM yields WHERE pocket_id = ? AND day < ?', [pid, ms]);
    return init + a + b + c;
  }

  /// Calcula y guarda el rendimiento diario de todos los bolsillos con tasa,
  /// hasta ayer (o hasta el vencimiento). Es idempotente. Devuelve cuántos días nuevos guardó.
  Future<int> accrueYields(DateTime now) async {
    final yesterday = addDays(dateOnly(now), -1);
    final allRates = await rates();
    var inserted = 0;

    for (final p in await pockets()) {
      final mine = allRates.where((r) => r.pocketId == p.id).toList();
      if (mine.isEmpty) continue;

      final from = p.accruedUntil != null
          ? addDays(dateOnly(p.accruedUntil!), 1)
          : dateOnly(mine.first.from);
      var to = yesterday;
      if (p.maturity != null && dateOnly(p.maturity!).isBefore(to)) {
        to = dateOnly(p.maturity!);
      }
      if (from.isAfter(to)) continue;

      final effects = <DateTime, double>{};
      final rows = await db.query('transactions',
          where: '(pocket_id = ? OR to_pocket_id = ?) AND date >= ? AND date < ?',
          whereArgs: [p.id, p.id, _ms(from), _ms(addDays(to, 1))]);
      for (final t in rows.map(Txn.fromMap)) {
        final k = dateOnly(t.date);
        var e = 0.0;
        if (t.pocketId == p.id) e += t.type == TxType.income ? t.amount : -t.amount;
        if (t.toPocketId == p.id && t.type == TxType.transfer) e += t.amount;
        effects[k] = (effects[k] ?? 0) + e;
      }

      final ys = computeYields(
        startBalance: await _balanceBefore(p.id!, from),
        from: from,
        to: to,
        effects: effects,
        rateAt: (d) => rateOn(mine, d),
      );

      await db.transaction((tx) async {
        for (final y in ys) {
          await tx.insert('yields', {'pocket_id': p.id, 'day': _ms(y.day), 'amount': y.amount},
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
        await tx.update('pockets', {'accrued_until': _ms(to)}, where: 'id = ?', whereArgs: [p.id]);
      });
      inserted += ys.length;
    }
    return inserted;
  }

  // ---- Respaldo ----
  Future<String> exportJson() async {
    return jsonEncode({
      'version': schemaVersion,
      'categories': await db.query('categories'),
      'wallets': await db.query('wallets'),
      'pockets': await db.query('pockets'),
      'rates': await db.query('rates'),
      'yields': await db.query('yields'),
      'transactions': await db.query('transactions'),
      'budgets': await db.query('budgets'),
      'recurring': await db.query('recurring'),
      'shopping': await db.query('shopping'),
    });
  }

  /// Reemplaza TODOS los datos por los del respaldo (acepta respaldos v1 y v2).
  /// Lanza FormatException si es inválido; en ese caso no cambia nada.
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
    final isV2 = decoded['wallets'] is List &&
        decoded['pockets'] is List &&
        decoded['rates'] is List &&
        decoded['yields'] is List;
    final data = decoded;

    Map<String, Object?> row(Object? r) => Map<String, Object?>.from(r as Map);

    await db.transaction((tx) async {
      for (final t in [
        'budgets', 'transactions', 'recurring', 'shopping', 'yields', 'rates', 'pockets', 'wallets', 'categories'
      ]) {
        await tx.delete(t);
      }
      for (final r in data['categories'] as List) {
        await tx.insert('categories', row(r));
      }
      int? defaultPocket;
      if (isV2) {
        for (final r in data['wallets'] as List) {
          await tx.insert('wallets', row(r));
        }
        for (final r in data['pockets'] as List) {
          await tx.insert('pockets', row(r));
        }
        for (final r in data['rates'] as List) {
          await tx.insert('rates', row(r));
        }
        for (final r in data['yields'] as List) {
          await tx.insert('yields', row(r));
        }
      } else {
        defaultPocket = await _insertWalletWithDefaultPocket(tx, _principal, 0);
      }
      if (data['recurring'] is List) {
        for (final r in data['recurring'] as List) {
          await tx.insert('recurring', row(r));
        }
      }
      if (data['shopping'] is List) {
        for (final r in data['shopping'] as List) {
          await tx.insert('shopping', row(r));
        }
      }
      for (final r in data['transactions'] as List) {
        final m = row(r);
        if (!isV2) {
          m['pocket_id'] = defaultPocket;
          m['to_pocket_id'] = null;
        }
        await tx.insert('transactions', m);
      }
      for (final r in data['budgets'] as List) {
        await tx.insert('budgets', row(r));
      }
    });
  }
}
