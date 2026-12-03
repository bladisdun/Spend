import 'package:flutter/material.dart';

/// Tipo de movimiento. Los rendimientos no son movimientos: viven en su propia tabla.
enum TxType { expense, income, transfer }

const Map<String, IconData> kIcons = {
  'restaurant': Icons.restaurant,
  'bus': Icons.directions_bus,
  'home': Icons.home,
  'health': Icons.favorite,
  'fun': Icons.movie,
  'school': Icons.school,
  'shop': Icons.shopping_bag,
  'work': Icons.work,
  'gift': Icons.card_giftcard,
  'savings': Icons.savings,
  'other': Icons.category,
  // Carteras
  'bank': Icons.account_balance,
  'card': Icons.credit_card,
  'cash': Icons.payments,
  'phone': Icons.smartphone,
  'trend': Icons.trending_up,
};

/// Íconos que se ofrecen al crear una cartera.
const List<String> kWalletIcons = ['bank', 'phone', 'cash', 'card', 'savings', 'trend'];

class Category {
  final int? id;
  final String name;
  final String icon;
  final int color;
  final TxType type;

  const Category({
    this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.type,
  });

  IconData get iconData => kIcons[icon] ?? Icons.category;
  Color get colorValue => Color(color);

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'icon': icon,
        'color': color,
        'type': type.name,
      };

  factory Category.fromMap(Map<String, Object?> m) => Category(
        id: m['id'] as int,
        name: m['name'] as String,
        icon: m['icon'] as String,
        color: m['color'] as int,
        type: TxType.values.byName(m['type'] as String),
      );
}

enum WalletKind { account, cash, credit }

extension WalletKindLabel on WalletKind {
  String get label => switch (this) {
        WalletKind.account => 'Cuenta',
        WalletKind.cash => 'Efectivo',
        WalletKind.credit => 'Tarjeta de crédito',
      };
}

/// Lugar donde está tu dinero: un banco, una billetera digital, efectivo, una tarjeta.
class Wallet {
  final int? id;
  final String name;
  final WalletKind kind;
  final String icon;
  final int color;
  final int? creditLimit; // solo tarjetas
  final int? cutDay; // día de corte (1-31)
  final int? payDay; // día de pago (1-31)

  const Wallet({
    this.id,
    required this.name,
    required this.kind,
    required this.icon,
    required this.color,
    this.creditLimit,
    this.cutDay,
    this.payDay,
  });

  bool get isCredit => kind == WalletKind.credit;
  IconData get iconData => kIcons[icon] ?? Icons.account_balance_wallet;
  Color get colorValue => Color(color);

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'kind': kind.name,
        'icon': icon,
        'color': color,
        'credit_limit': creditLimit,
        'cut_day': cutDay,
        'pay_day': payDay,
      };

  factory Wallet.fromMap(Map<String, Object?> m) => Wallet(
        id: m['id'] as int,
        name: m['name'] as String,
        kind: WalletKind.values.byName(m['kind'] as String),
        icon: m['icon'] as String,
        color: m['color'] as int,
        creditLimit: m['credit_limit'] as int?,
        cutDay: m['cut_day'] as int?,
        payDay: m['pay_day'] as int?,
      );
}

/// División dentro de una cartera: una cajita, un CDT, el saldo disponible.
class Pocket {
  final int? id;
  final int walletId;
  final String name;
  final bool isDefault;
  final int initial; // saldo inicial; negativo = deuda en tarjetas
  final DateTime? maturity; // vencimiento (CDT)
  final DateTime? accruedUntil; // último día con rendimiento calculado

  const Pocket({
    this.id,
    required this.walletId,
    required this.name,
    this.isDefault = false,
    this.initial = 0,
    this.maturity,
    this.accruedUntil,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'wallet_id': walletId,
        'name': name,
        'is_default': isDefault ? 1 : 0,
        'initial': initial,
        'maturity': maturity?.millisecondsSinceEpoch,
        'accrued_until': accruedUntil?.millisecondsSinceEpoch,
      };

  factory Pocket.fromMap(Map<String, Object?> m) => Pocket(
        id: m['id'] as int,
        walletId: m['wallet_id'] as int,
        name: m['name'] as String,
        isDefault: (m['is_default'] as int) == 1,
        initial: m['initial'] as int,
        maturity: m['maturity'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['maturity'] as int),
        accruedUntil: m['accrued_until'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['accrued_until'] as int),
      );
}

/// Tasa efectiva anual (fracción: 0.105 = 10,5 %) vigente desde [from].
class RateEntry {
  final int? id;
  final int pocketId;
  final double rate;
  final DateTime from;

  const RateEntry({this.id, required this.pocketId, required this.rate, required this.from});

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'pocket_id': pocketId,
        'rate_ea': rate,
        'from_date': from.millisecondsSinceEpoch,
      };

  factory RateEntry.fromMap(Map<String, Object?> m) => RateEntry(
        id: m['id'] as int,
        pocketId: m['pocket_id'] as int,
        rate: (m['rate_ea'] as num).toDouble(),
        from: DateTime.fromMillisecondsSinceEpoch(m['from_date'] as int),
      );
}

class Txn {
  final int? id;
  final int amount; // en pesos, siempre positivo
  final TxType type;
  final int? categoryId; // null en transferencias
  final int pocketId; // origen (o único bolsillo)
  final int? toPocketId; // destino, solo transferencias
  final DateTime date;
  final String note;

  const Txn({
    this.id,
    required this.amount,
    required this.type,
    this.categoryId,
    required this.pocketId,
    this.toPocketId,
    required this.date,
    this.note = '',
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'amount': amount,
        'type': type.name,
        'category_id': categoryId,
        'pocket_id': pocketId,
        'to_pocket_id': toPocketId,
        'date': date.millisecondsSinceEpoch,
        'note': note,
      };

  factory Txn.fromMap(Map<String, Object?> m) => Txn(
        id: m['id'] as int,
        amount: m['amount'] as int,
        type: TxType.values.byName(m['type'] as String),
        categoryId: m['category_id'] as int?,
        pocketId: m['pocket_id'] as int,
        toPocketId: m['to_pocket_id'] as int?,
        date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
        note: (m['note'] as String?) ?? '',
      );
}

class MonthTotal {
  final DateTime month;
  final int income;
  final int expense;
  const MonthTotal(this.month, this.income, this.expense);
}
