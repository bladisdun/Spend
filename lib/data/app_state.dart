import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:intl/intl.dart';

import 'models.dart';
import 'repo.dart';
import 'yield.dart';

final _number = NumberFormat.decimalPattern('es_CO');
String formatMoney(int v) => v < 0 ? '-\$${_number.format(-v)}' : '\$${_number.format(v)}';

/// 0.105 -> "10,5 %"
String formatRate(double fraction) {
  final pct = fraction * 100;
  final s = NumberFormat('0.##', 'es_CO').format(pct);
  return '$s %';
}

class AppState extends ChangeNotifier {
  final Repo repo;
  AppState(this.repo);

  bool hideBalance = false;

  void toggleHideBalance() {
    hideBalance = !hideBalance;
    notifyListeners();
  }

  DateTime month = monthStart(DateTime.now());
  List<Category> categories = [];
  List<Txn> txns = [];
  Map<int, int> budgets = {};
  Map<int, int> spent = {};
  List<MonthTotal> history = [];

  List<Wallet> wallets = [];
  List<Pocket> pockets = [];
  Map<int, double> balances = {};
  Map<int, List<RateEntry>> rates = {};
  Map<int, double> yieldTotals = {};
  double monthYield = 0;
  int? lastPocketId;

  // ---- Presupuestos ----
  /// Suma de límites y gasto de las categorías que tienen presupuesto.
  int get budgetLimit => budgets.values.fold(0, (a, b) => a + b);
  int get budgetSpent => budgets.keys.fold(0, (a, id) => a + (spent[id] ?? 0));

  // ---- Mes seleccionado ----
  /// Ingresos del mes: movimientos de tipo ingreso más rendimientos.
  int get income =>
      txns.where((t) => t.type == TxType.income).fold(0, (a, t) => a + t.amount) +
      monthYield.round();
  int get expense =>
      txns.where((t) => t.type == TxType.expense).fold(0, (a, t) => a + t.amount);
  int get balance => income - expense;

  // ---- Carteras ----
  Wallet? wallet(int id) {
    for (final w in wallets) {
      if (w.id == id) return w;
    }
    return null;
  }

  Pocket? pocket(int id) {
    for (final p in pockets) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<Pocket> pocketsOf(int walletId) => pockets.where((p) => p.walletId == walletId).toList();

  Pocket? defaultPocketOf(int walletId) {
    for (final p in pockets) {
      if (p.walletId == walletId && p.isDefault) return p;
    }
    return null;
  }

  int balanceOfPocket(int id) => (balances[id] ?? 0).round();

  int balanceOfWallet(Wallet w) =>
      pocketsOf(w.id!).fold<double>(0, (a, p) => a + (balances[p.id] ?? 0)).round();

  /// Patrimonio: todo lo que tienes menos lo que debes (las tarjetas restan).
  int get totalBalance => balances.values.fold<double>(0, (a, b) => a + b).round();

  /// Deuda total en tarjetas de crédito (número positivo).
  int get debts => wallets
      .where((w) => w.isCredit)
      .fold(0, (a, w) => a + (balanceOfWallet(w) < 0 ? -balanceOfWallet(w) : 0));

  int get assets => totalBalance + debts;

  /// Cuánto de la tarjeta ya se usó (deuda positiva).
  int creditUsed(Wallet w) {
    final b = balanceOfWallet(w);
    return b < 0 ? -b : 0;
  }

  /// "Nu" si es el bolsillo por defecto; "Nu · Viaje" si no.
  String pocketLabel(int id) {
    final p = pocket(id);
    if (p == null) return 'Sin bolsillo';
    final w = wallet(p.walletId);
    if (p.isDefault || w == null) return w?.name ?? p.name;
    return '${w.name} · ${p.name}';
  }

  /// Tasa vigente hoy, o null si el bolsillo no rinde.
  double? currentRate(int pocketId) {
    final list = rates[pocketId];
    if (list == null || list.isEmpty) return null;
    final r = rateOn(list, DateTime.now());
    return (r == null || r <= 0) ? null : r;
  }

  /// Bolsillo sugerido para un movimiento nuevo.
  int? get suggestedPocketId {
    if (lastPocketId != null && pocket(lastPocketId!) != null) return lastPocketId;
    for (final w in wallets) {
      final p = defaultPocketOf(w.id!);
      if (p != null) return p.id;
    }
    return pockets.isEmpty ? null : pockets.first.id;
  }

  // ---- Categorías ----
  Category? category(int? id) {
    if (id == null) return null;
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<Category> categoriesOf(TxType t) => categories.where((c) => c.type == t).toList();

  // ---- Carga ----
  /// Primera carga: calcula los rendimientos pendientes y lee todo.
  Future<void> init() async {
    await repo.accrueYields(DateTime.now());
    await load();
  }

  /// Al volver a abrir la app: pone al día los rendimientos.
  Future<void> refreshAccrual() async {
    final n = await repo.accrueYields(DateTime.now());
    if (n > 0) await load();
  }

  Future<void> load() async {
    categories = await repo.categories();
    txns = await repo.txnsInMonth(month);
    budgets = await repo.budgets();
    spent = await repo.spentByCategory(month);
    history = await repo.lastMonths(month, 6);
    wallets = await repo.wallets();
    pockets = await repo.pockets();
    balances = await repo.balances();
    yieldTotals = await repo.yieldTotals();
    monthYield = await repo.yieldBetween(month, nextMonth(month));
    final all = await repo.rates();
    rates = {};
    for (final r in all) {
      rates.putIfAbsent(r.pocketId, () => []).add(r);
    }
    notifyListeners();
  }

  Future<void> setMonth(DateTime m) async {
    month = monthStart(m);
    await load();
  }

  Future<void> shiftMonth(int delta) =>
      setMonth(DateTime(month.year, month.month + delta));

  // ---- Movimientos ----
  Future<void> saveTxn(Txn t) async {
    if (t.id == null) {
      await repo.addTxn(t);
    } else {
      await repo.updateTxn(t);
    }
    lastPocketId = t.pocketId;
    await load();
  }

  Future<void> deleteTxn(int id) async {
    await repo.deleteTxn(id);
    await load();
  }

  // ---- Presupuestos ----
  Future<void> setBudget(int categoryId, int? limit) async {
    await repo.setBudget(categoryId, limit);
    await load();
  }

  // ---- Categorías ----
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

  // ---- Carteras y bolsillos ----
  Future<void> saveWallet(Wallet w, {int initial = 0}) async {
    if (w.id == null) {
      await repo.addWallet(w, initial: initial);
    } else {
      await repo.updateWallet(w);
    }
    await load();
  }

  Future<bool> deleteWallet(int id) async {
    final ok = await repo.deleteWallet(id);
    await load();
    return ok;
  }

  /// Guarda el bolsillo. Si [newRate] (fracción) cambia respecto a la vigente,
  /// registra una tasa nueva desde hoy. Devuelve el id del bolsillo.
  Future<int> savePocket(Pocket p, {double? newRate}) async {
    final int id;
    if (p.id == null) {
      id = await repo.addPocket(p);
    } else {
      await repo.updatePocket(p);
      id = p.id!;
    }
    if (newRate != null) {
      final current = rates[id] == null ? null : rateOn(rates[id]!, DateTime.now());
      if (current == null || (current - newRate).abs() > 1e-9) {
        await repo.addRate(id, newRate, DateTime.now());
      }
    }
    await load();
    return id;
  }

  Future<bool> deletePocket(int id) async {
    final ok = await repo.deletePocket(id);
    await load();
    return ok;
  }

  Future<void> importBackup(String json) async {
    await repo.importJson(json);
    await load();
  }
}
