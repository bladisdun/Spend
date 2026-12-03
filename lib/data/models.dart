import 'package:flutter/material.dart';

enum TxType { expense, income }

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
};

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

class Txn {
  final int? id;
  final int amount; // en pesos, siempre positivo
  final TxType type;
  final int categoryId;
  final DateTime date;
  final String note;

  const Txn({
    this.id,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.date,
    this.note = '',
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'amount': amount,
        'type': type.name,
        'category_id': categoryId,
        'date': date.millisecondsSinceEpoch,
        'note': note,
      };

  factory Txn.fromMap(Map<String, Object?> m) => Txn(
        id: m['id'] as int,
        amount: m['amount'] as int,
        type: TxType.values.byName(m['type'] as String),
        categoryId: m['category_id'] as int,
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
