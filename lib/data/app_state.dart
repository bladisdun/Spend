import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:intl/intl.dart';

import 'models.dart';
import 'repo.dart';

final _number = NumberFormat.decimalPattern('es_CO');
String formatMoney(int v) => '\$${_number.format(v)}';

class AppState extends ChangeNotifier {
  final Repo repo;
  AppState(this.repo);

  bool hideBalance = false;

  void toggleHideBalance() {
    hideBalance = !hideBalance;
    notifyListeners();
  }

  /// Suma de límites y gasto de las categorías que tienen presupuesto.
  int get budgetLimit => budgets.values.fold(0, (a, b) => a + b);
  int get budgetSpent =>
      budgets.keys.fold(0, (a, id) => a + (spent[id] ?? 0));

  DateTime month = monthStart(DateTime.now());
  List<Category> categories = [];
  List<Txn> txns = [];
  Map<int, int> budgets = {};
  Map<int, int> spent = {};
  List<MonthTotal> history = [];

  int get income => txns.where((t) => t.type == TxType.income).fold(0, (a, t) => a + t.amount);
  int get expense => txns.where((t) => t.type == TxType.expense).fold(0, (a, t) => a + t.amount);
  int get balance => income - expense;

  Category? category(int id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<Category> categoriesOf(TxType t) => categories.where((c) => c.type == t).toList();

  Future<void> load() async {
    categories = await repo.categories();
    txns = await repo.txnsInMonth(month);
    budgets = await repo.budgets();
    spent = await repo.spentByCategory(month);
    history = await repo.lastMonths(month, 6);
    notifyListeners();
  }

  Future<void> setMonth(DateTime m) async {
    month = monthStart(m);
    await load();
  }

  Future<void> shiftMonth(int delta) =>
      setMonth(DateTime(month.year, month.month + delta));

  Future<void> saveTxn(Txn t) async {
    if (t.id == null) {
      await repo.addTxn(t);
    } else {
      await repo.updateTxn(t);
    }
    await load();
  }

  Future<void> deleteTxn(int id) async {
    await repo.deleteTxn(id);
    await load();
  }

  Future<void> setBudget(int categoryId, int? limit) async {
    await repo.setBudget(categoryId, limit);
    await load();
  }

  Future<void> saveCategory(Category c) async {
    if (c.id == null) {
      await repo.addCategory(c);
    } else {
      await repo.updateCategory(c);
    }
    await load();
  }

  Future<bool> deleteCategory(int id) async {
    final ok = await repo.deleteCategory(id);
    await load();
    return ok;
  }

  Future<void> importBackup(String json) async {
    await repo.importJson(json);
    await load();
  }
}
