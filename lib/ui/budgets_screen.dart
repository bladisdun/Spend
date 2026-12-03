import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'widgets.dart';

/// Color según uso: verde <80 %, ámbar 80–100 %, rojo >100 %.
Color budgetColor(double ratio) =>
    ratio > 1 ? Colors.red.shade600 : (ratio >= 0.8 ? Colors.amber.shade700 : Colors.green.shade600);

class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  Future<void> _edit(BuildContext context, Category c, int? current) async {
    final s = context.read<AppState>();
    final ctrl = TextEditingController(text: current?.toString() ?? '');
    final result = await showDialog<int?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Presupuesto: ${c.name}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'Límite mensual', prefixText: '\$ '),
        ),
        actions: [
          if (current != null)
            TextButton(onPressed: () => Navigator.pop(ctx, 0), child: const Text('Quitar')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text) ?? 0),
              child: const Text('Guardar')),
        ],
      ),
    );
    if (result != null) await s.setBudget(c.id!, result);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cats = s.categoriesOf(TxType.expense);
    return Scaffold(
      appBar: AppBar(title: const MonthBar(), centerTitle: true),
      body: ListView(padding: const EdgeInsets.only(bottom: 96), children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text('Toca una categoría para fijar su límite mensual.'),
        ),
        for (final c in cats) _row(context, s, c),
      ]),
    );
  }

  Widget _row(BuildContext context, AppState s, Category c) {
    final limit = s.budgets[c.id];
    final spent = s.spent[c.id] ?? 0;
    final ratio = limit == null ? 0.0 : spent / limit;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: c.colorValue.withValues(alpha: 0.18),
        child: Icon(c.iconData, color: c.colorValue),
      ),
      title: Text(c.name),
      subtitle: limit == null
          ? Text('Sin límite · gastado ${formatMoney(spent)}')
          : Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0),
                  color: budgetColor(ratio),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 4),
                Text(spent > limit
                    ? '${formatMoney(spent)} de ${formatMoney(limit)} · te pasaste ${formatMoney(spent - limit)}'
                    : '${formatMoney(spent)} de ${formatMoney(limit)} · quedan ${formatMoney(limit - spent)}'),
              ]),
            ),
      trailing: const Icon(Icons.edit_outlined, size: 18),
      onTap: () => _edit(context, c, limit),
    );
  }
}
