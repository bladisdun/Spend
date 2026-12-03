import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/data/app_state.dart';
import 'package:gastos/data/models.dart';
import 'package:gastos/data/recurring.dart';
import 'package:gastos/data/reminders.dart';
import 'package:gastos/data/repo.dart';
import 'package:gastos/data/widget_publisher.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeWidgets implements WidgetPublisher {
  PendingWidgetData? last;
  @override
  Future<void> publishPending(PendingWidgetData d) async => last = d;
}

class FakeScheduler implements ReminderScheduler {
  List<ReminderItem> last = [];
  int permissionRequests = 0;
  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<void> replaceAll(List<ReminderItem> items) async => last = items;
}

Recurring rec({
  String name = 'Netflix',
  int amount = 44900,
  Frequency f = Frequency.monthly,
  required DateTime due,
  DateTime? end,
  int? remind,
  bool active = true,
  int category = 1,
  int pocket = 1,
}) =>
    Recurring(
        id: 1,
        name: name,
        amount: amount,
        categoryId: category,
        pocketId: pocket,
        frequency: f,
        anchorDay: due.day,
        nextDue: due,
        endDate: end,
        remindDays: remind,
        active: active);

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('fechas', () {
    test('mensual: el día 31 cae el último día y vuelve al 31', () {
      var d = DateTime(2026, 1, 31);
      d = nextOccurrence(d, Frequency.monthly, 31);
      expect(d, DateTime(2026, 2, 28));
      d = nextOccurrence(d, Frequency.monthly, 31);
      expect(d, DateTime(2026, 3, 31));
      d = nextOccurrence(d, Frequency.monthly, 31);
      expect(d, DateTime(2026, 4, 30));
    });

    test('año bisiesto, cambio de año y frecuencias largas', () {
      expect(nextOccurrence(DateTime(2027, 1, 31), Frequency.monthly, 31), DateTime(2027, 2, 28));
      expect(nextOccurrence(DateTime(2028, 1, 31), Frequency.monthly, 31), DateTime(2028, 2, 29));
      expect(nextOccurrence(DateTime(2026, 12, 15), Frequency.monthly, 15), DateTime(2027, 1, 15));
      expect(nextOccurrence(DateTime(2026, 11, 10), Frequency.quarterly, 10), DateTime(2027, 2, 10));
      expect(nextOccurrence(DateTime(2026, 8, 5), Frequency.semiannual, 5), DateTime(2027, 2, 5));
      expect(nextOccurrence(DateTime(2026, 2, 28), Frequency.yearly, 29), DateTime(2027, 2, 28));
      expect(nextOccurrence(DateTime(2026, 12, 30), Frequency.weekly, 30), DateTime(2027, 1, 6));
    });

    test('costo mensual equivalente', () {
      expect(monthlyCost(rec(amount: 120000, f: Frequency.yearly, due: DateTime(2026, 5, 1))), 10000);
      expect(monthlyCost(rec(amount: 30000, f: Frequency.quarterly, due: DateTime(2026, 5, 1))), 10000);
      expect(monthlyCost(rec(amount: 44900, due: DateTime(2026, 5, 1))), 44900);
      expect(monthlyCost(rec(amount: 12000, f: Frequency.weekly, due: DateTime(2026, 5, 1))),
          closeTo(12000 * 52 / 12, 1e-9));
    });

    test('etiquetas de vencimiento', () {
      final today = DateTime(2026, 12, 3);
      expect(dueLabel(DateTime(2026, 12, 3), today), 'Hoy');
      expect(dueLabel(DateTime(2026, 12, 4), today), 'Mañana');
      expect(dueLabel(DateTime(2026, 12, 8), today), 'En 5 días');
      expect(dueLabel(DateTime(2026, 12, 2), today), 'Ayer');
      expect(dueLabel(DateTime(2026, 11, 30), today), 'Hace 3 días');
    });
  });

  group('ocurrencias y avisos', () {
    test('cobros dentro de un mes, respetando la fecha de fin', () {
      final r = rec(due: DateTime(2026, 12, 20), end: DateTime(2027, 2, 15));
      expect(occurrencesBetween(r, DateTime(2026, 12), DateTime(2027, 1)).map((o) => o.date),
          [DateTime(2026, 12, 20)]);
      expect(occurrencesBetween(r, DateTime(2027, 2), DateTime(2027, 3)), isEmpty); // 20 feb > fin
    });

    test('un cobro semanal aparece varias veces en el mes; pausado, ninguna', () {
      final w = rec(f: Frequency.weekly, due: DateTime(2026, 12, 1));
      expect(occurrencesBetween(w, DateTime(2026, 12), DateTime(2027, 1)).length, 5);
      expect(occurrencesBetween(rec(due: DateTime(2026, 12, 1), active: false), DateTime(2026, 12), DateTime(2027, 1)), isEmpty);
    });

    test('un cobro vencido sin confirmar cuenta en su mes', () {
      final r = rec(due: DateTime(2026, 11, 28));
      expect(occurrencesBetween(r, DateTime(2026, 11), DateTime(2026, 12)).length, 1);
    });

    test('aviso a las 9:00, N días antes; solo los que faltan por sonar', () {
      expect(reminderTime(DateTime(2026, 12, 10), 2), DateTime(2026, 12, 8, 9));
      expect(reminderTime(DateTime(2026, 3, 1), 2), DateTime(2026, 2, 27, 9));
      final r = rec(due: DateTime(2026, 12, 10), remind: 2);
      final now = DateTime(2026, 12, 8, 10); // el aviso de las 9:00 ya pasó
      final up = upcomingReminders(r, now, horizonDays: 40);
      expect(up.first.date, DateTime(2027, 1, 10));
      expect(upcomingReminders(rec(due: DateTime(2026, 12, 10)), now), isEmpty); // sin aviso
    });
  });

  group('repositorio', () {
    late Repo repo;
    late int pid;
    late int cat;
    setUp(() async {
      repo = Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false));
      pid = (await repo.pockets()).first.id!;
      cat = (await repo.categories()).firstWhere((c) => c.name == 'Ocio').id!;
    });

    Recurring base({DateTime? due, DateTime? end}) {
      final d = due ?? DateTime(2026, 1, 31);
      return Recurring(
          name: 'Netflix',
          amount: 44900,
          categoryId: cat,
          pocketId: pid,
          frequency: Frequency.monthly,
          anchorDay: d.day,
          nextDue: d,
          endDate: end);
    }

    test('confirmar crea el gasto enlazado, descuenta y avanza al siguiente cobro', () async {
      final id = await repo.addRecurring(base());
      final r = (await repo.recurrings()).single;
      await repo.confirmRecurring(r);

      final t = (await repo.db.query('transactions')).single;
      expect(t['amount'], 44900);
      expect(t['type'], 'expense');
      expect(t['recurring_id'], id);
      expect(t['category_id'], cat);
      expect(t['note'], 'Netflix');
      expect((await repo.balances())[pid], -44900);
      expect((await repo.recurrings()).single.nextDue, DateTime(2026, 2, 28));
    });

    test('confirmar con otro monto y fecha (cobro variable)', () async {
      await repo.addRecurring(base());
      final r = (await repo.recurrings()).single;
      await repo.confirmRecurring(r, amount: 51000, date: DateTime(2026, 2, 2, 10));
      final t = (await repo.db.query('transactions')).single;
      expect(t['amount'], 51000);
      expect(DateTime.fromMillisecondsSinceEpoch(t['date'] as int), DateTime(2026, 2, 2, 10));
    });

    test('omitir avanza sin registrar nada', () async {
      await repo.addRecurring(base());
      await repo.skipRecurring((await repo.recurrings()).single);
      expect(await repo.db.query('transactions'), isEmpty);
      expect((await repo.recurrings()).single.nextDue, DateTime(2026, 2, 28));
    });

    test('al pasar la fecha de fin se desactiva solo', () async {
      await repo.addRecurring(base(due: DateTime(2026, 3, 10), end: DateTime(2026, 4, 5)));
      await repo.confirmRecurring((await repo.recurrings()).single); // 10 mar -> 10 abr > fin
      final r = (await repo.recurrings()).single;
      expect(r.active, isFalse);
    });

    test('borrar conserva los gastos ya registrados; no se borra una cuenta o categoría en uso', () async {
      final id = await repo.addRecurring(base());
      expect(await repo.deleteCategory(cat), isFalse);
      expect(await repo.deleteWallet((await repo.wallets()).first.id!), isFalse);
      await repo.confirmRecurring((await repo.recurrings()).single);
      await repo.deleteRecurring(id);
      expect(await repo.recurrings(), isEmpty);
      final t = (await repo.db.query('transactions')).single;
      expect(t['recurring_id'], isNull);
    });

    test('exportar e importar conserva las suscripciones', () async {
      await repo.addRecurring(base());
      final json = await repo.exportJson();
      final other = Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false));
      await other.importJson(json);
      expect(await other.exportJson(), json);
      expect((await other.recurrings()).single.name, 'Netflix');
    });

    test('migra una base v2 existente a v3 sin perder nada', () async {
      final dir = await Directory.systemTemp.createTemp('gastos_mig3');
      final path = '${dir.path}/v2.db';
      final old = await openDatabase(path, version: 2, onCreate: (db, _) async {
        await db.execute('CREATE TABLE categories(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, icon TEXT NOT NULL, color INTEGER NOT NULL, type TEXT NOT NULL)');
        await db.execute('CREATE TABLE wallets(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, kind TEXT NOT NULL, icon TEXT NOT NULL, color INTEGER NOT NULL, credit_limit INTEGER, cut_day INTEGER, pay_day INTEGER)');
        await db.execute('CREATE TABLE pockets(id INTEGER PRIMARY KEY AUTOINCREMENT, wallet_id INTEGER NOT NULL, name TEXT NOT NULL, is_default INTEGER NOT NULL DEFAULT 0, initial INTEGER NOT NULL DEFAULT 0, maturity INTEGER, accrued_until INTEGER)');
        await db.execute('CREATE TABLE rates(id INTEGER PRIMARY KEY AUTOINCREMENT, pocket_id INTEGER NOT NULL, rate_ea REAL NOT NULL, from_date INTEGER NOT NULL)');
        await db.execute('CREATE TABLE yields(pocket_id INTEGER NOT NULL, day INTEGER NOT NULL, amount REAL NOT NULL, PRIMARY KEY(pocket_id, day))');
        await db.execute("CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, amount INTEGER NOT NULL, type TEXT NOT NULL, category_id INTEGER, pocket_id INTEGER NOT NULL, to_pocket_id INTEGER, date INTEGER NOT NULL, note TEXT NOT NULL DEFAULT '')");
        await db.execute('CREATE TABLE budgets(category_id INTEGER PRIMARY KEY, monthly_limit INTEGER NOT NULL)');
        await db.insert('categories', {'name': 'Comida', 'icon': 'restaurant', 'color': 1, 'type': 'expense'});
        await db.insert('wallets', {'name': 'Nu', 'kind': 'account', 'icon': 'bank', 'color': 1});
        await db.insert('pockets', {'wallet_id': 1, 'name': 'Disponible', 'is_default': 1, 'initial': 500});
        await db.insert('transactions', {'amount': 100, 'type': 'expense', 'category_id': 1, 'pocket_id': 1, 'date': 1780000000000, 'note': 'x'});
      });
      await old.close();

      final m = Repo(await openGastosDb(path));
      expect((await m.db.query('transactions')).single['amount'], 100);
      expect((await m.db.query('transactions')).single['recurring_id'], isNull);
      expect((await m.balances())[1], 400);
      expect(await m.recurrings(), isEmpty);
      await m.addRecurring(Recurring(
          name: 'X', amount: 1, categoryId: 1, pocketId: 1, frequency: Frequency.monthly,
          anchorDay: 1, nextDue: DateTime(2026, 1, 1)));
      expect((await m.recurrings()).length, 1);
      await dir.delete(recursive: true);
    });
  });

  group('estado', () {
    test('totales del mes, por categoría y costo mensual/anual', () async {
      final repo = Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false));
      final pid = (await repo.pockets()).first.id!;
      final cats = await repo.categories();
      final ocio = cats.firstWhere((c) => c.name == 'Ocio').id!;
      final hogar = cats.firstWhere((c) => c.name == 'Hogar').id!;
      final now = DateTime.now();
      final day = DateTime(now.year, now.month, 28);

      await repo.addRecurring(Recurring(name: 'Netflix', amount: 44900, categoryId: ocio, pocketId: pid,
          frequency: Frequency.monthly, anchorDay: 28, nextDue: day));
      await repo.addRecurring(Recurring(name: 'Seguro', amount: 240000, categoryId: hogar, pocketId: pid,
          frequency: Frequency.yearly, anchorDay: 28, nextDue: day));
      final fake = FakeScheduler();
      final s = AppState(repo, reminders: fake);
      await s.init();

      expect(s.pendingTotal, 44900 + 240000);
      expect(s.pendingByCategory, {ocio: 44900, hogar: 240000});
      expect(s.monthlyCommitted, 44900 + 20000);
      expect(s.yearlyCommitted, 44900 * 12 + 240000);
    });

    test('confirmar un cobro baja lo pendiente y crea el gasto del mes', () async {
      final repo = Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false));
      final pid = (await repo.pockets()).first.id!;
      final ocio = (await repo.categories()).firstWhere((c) => c.name == 'Ocio').id!;
      final now = DateTime.now();
      final s = AppState(repo, reminders: FakeScheduler());
      await s.init();
      await s.saveRecurring(Recurring(name: 'Spotify', amount: 20000, categoryId: ocio, pocketId: pid,
          frequency: Frequency.monthly, anchorDay: now.day, nextDue: DateTime(now.year, now.month, now.day)));
      expect(s.dueRecurrings.length, 1);
      expect(s.pendingTotal, 20000);

      await s.confirmRecurring(s.recurrings.single);
      expect(s.dueRecurrings, isEmpty);
      expect(s.expense, 20000);
      expect(s.pendingTotal, 0); // el siguiente cobro cae el mes que viene
    });

    test('widget Por pagar: se publica al cambiar y baja al confirmar', () async {
      final repo = Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false));
      final pid = (await repo.pockets()).first.id!;
      final ocio = (await repo.categories()).firstWhere((c) => c.name == 'Ocio').id!;
      final now = DateTime.now();
      final w = FakeWidgets();
      final s = AppState(repo, widgets: w);
      await s.init();
      expect(w.last!.subtitle, 'Todo al día');
      await s.saveRecurring(Recurring(name: 'Netflix', amount: 30000, categoryId: ocio, pocketId: pid,
          frequency: Frequency.monthly, anchorDay: now.day, nextDue: DateTime(now.year, now.month, now.day)));
      expect(w.last!.total, '\$30.000');
      expect(w.last!.subtitle, '1 cobro pendiente');
      expect(w.last!.rows.single.name, 'Netflix · Hoy');
      await s.confirmRecurring(s.recurrings.single);
      expect(w.last!.subtitle, 'Todo al día');
      expect(w.last!.rows, isEmpty);
    });

    test('recordatorios: se programan con título claro y se piden permisos una sola vez', () async {
      final repo = Repo(await openGastosDb(inMemoryDatabasePath, singleInstance: false));
      final pid = (await repo.pockets()).first.id!;
      final ocio = (await repo.categories()).firstWhere((c) => c.name == 'Ocio').id!;
      final fake = FakeScheduler();
      final s = AppState(repo, reminders: fake);
      await s.init();
      final due = DateTime.now().add(const Duration(days: 10));
      final due0 = DateTime(due.year, due.month, due.day);

      await s.saveRecurring(Recurring(name: 'Netflix', amount: 44900, categoryId: ocio, pocketId: pid,
          frequency: Frequency.monthly, anchorDay: due0.day, nextDue: due0, remindDays: 2));
      await s.saveRecurring(Recurring(name: 'Gimnasio', amount: 90000, categoryId: ocio, pocketId: pid,
          frequency: Frequency.monthly, anchorDay: due0.day, nextDue: due0)); // sin aviso

      expect(fake.permissionRequests, 1);
      expect(fake.last, isNotEmpty);
      expect(fake.last.every((i) => i.title.startsWith('Netflix se cobra en 2 días')), isTrue);
      expect(fake.last.first.when, DateTime(due0.year, due0.month, due0.day - 2, 9));
      expect(fake.last.first.body, '\$44.900 · Principal');
      expect(fake.last.map((i) => i.id).toSet().length, fake.last.length); // ids únicos

      await s.deleteRecurring(s.recurrings.first.id!);
      expect(fake.last, isEmpty);
    });
  });
}
