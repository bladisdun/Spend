import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'recurring_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Color según uso: <80 % tinta, 80–100 % ámbar, >100 % rojo.
Color budgetColor(double ratio) =>
    ratio > 1 ? Tk.danger : (ratio >= 0.8 ? Tk.warn : Tk.ink);

class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  Future<void> _edit(BuildContext context, Category c, int? current) async {
    final s = context.read<AppState>();
    final ctrl = TextEditingController(text: current?.toString() ?? '');
    final result = await showDialog<int?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Presupuesto de ${c.name}'),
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
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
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
    final text = Theme.of(context).textTheme;
    final cats = s.categoriesOf(TxType.expense);
    final limit = s.budgetLimit;
    final spent = s.budgetSpent;
    final left = limit - spent;
    final ratio = limit == 0 ? 0.0 : spent / limit;

    return Scaffold(
      appBar: AppBar(
        title: const MonthPill(),
        centerTitle: false,
        titleSpacing: Tk.s2,
      ),
      body: SheetPage(
        header: Padding(
          padding: const EdgeInsets.fromLTRB(Tk.s5, Tk.s4, Tk.s5, Tk.s6),
          child: limit == 0
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Sin presupuestos', style: text.headlineMedium),
                  const SizedBox(height: Tk.s2),
                  Text('Toca una categoría para fijar su límite mensual.',
                      style: text.bodyMedium?.copyWith(color: Tk.inkSoft)),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(left >= 0 ? 'Te quedan' : 'Te pasaste',
                      style: text.bodyMedium?.copyWith(color: Tk.inkSoft)),
                  const SizedBox(height: Tk.s1),
                  Text(formatMoney(left.abs()),
                      style: text.headlineLarge?.copyWith(
                          color: left >= 0 ? Tk.ink : Tk.danger)),
                  const SizedBox(height: Tk.s4),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('Límite total', style: text.titleSmall),
                    Text(formatMoney(limit), style: text.titleSmall),
                  ]),
                  const SizedBox(height: Tk.s2),
                  LimitBar(ratio: ratio, color: budgetColor(ratio)),
                  const SizedBox(height: Tk.s2),
                  Text('Gastado ${formatMoney(spent)}', style: text.bodySmall),
                ]),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Tk.s4, vertical: Tk.s1),
            child: Material(
              color: Tk.chip,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tk.rTile)),
              child: InkWell(
                borderRadius: BorderRadius.circular(Tk.rTile),
                onTap: () => openRecurringScreen(context),
                child: Padding(
                  padding: const EdgeInsets.all(Tk.s4),
                  child: Row(children: [
                    const Icon(Icons.autorenew),
                    const SizedBox(width: Tk.s3),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Suscripciones y recurrentes', style: text.titleSmall),
                        Text(
                            s.activeRecurrings.isEmpty
                                ? 'Registra lo que pagas cada mes'
                                : '${formatMoney(s.monthlyCommitted)} al mes · ${formatMoney(s.pendingTotal)} por pagar',
                            style: text.bodySmall),
                      ]),
                    ),
                    const Icon(Icons.chevron_right, color: Tk.inkSoft),
                  ]),
                ),
              ),
            ),
          ),
          const SheetTitle('Por categoría'),
          for (final c in cats) _row(context, s, c),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, AppState s, Category c) {
    final text = Theme.of(context).textTheme;
    final limit = s.budgets[c.id];
    final spent = s.spent[c.id] ?? 0;
    final ratio = limit == null ? 0.0 : spent / limit;
    final pend = s.pendingByCategory[c.id] ?? 0;
    final over = limit != null && spent > limit;
    final willOver = limit != null && !over && spent + pend > limit;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Tk.s4, vertical: Tk.s1),
      child: Semantics(
        button: true,
        label: limit == null
            ? '${c.name}, sin límite. Toca para fijarlo'
            : '${c.name}, ${formatMoney(spent)} de ${formatMoney(limit)}. Toca para editar',
        child: Material(
          color: Tk.surface,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Tk.rTile),
              side: const BorderSide(color: Tk.line)),
          child: InkWell(
            borderRadius: BorderRadius.circular(Tk.rTile),
            onTap: () => _edit(context, c, limit),
            child: Padding(
              padding: const EdgeInsets.all(Tk.s3),
              child: Row(children: [
                CategoryDot(c),
                const SizedBox(width: Tk.s3),
                Expanded(
                  child: limit == null
                      ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c.name, style: text.titleSmall),
                          Text(
                              spent > 0
                                  ? 'Sin límite · gastado ${formatMoney(spent)}'
                                  : 'Sin límite',
                              style: text.bodySmall),
                        ])
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            Text(c.name, style: text.titleSmall),
                            Text(formatMoney(limit), style: text.titleSmall),
                          ]),
                          const SizedBox(height: Tk.s2),
                          LimitBar(ratio: ratio, color: budgetColor(ratio), pendingRatio: pend / limit),
                          const SizedBox(height: Tk.s2),
                          if (pend > 0)
                            Text(
                                willOver
                                    ? 'Con los ${formatMoney(pend)} por pagar te pasarás'
                                    : '${formatMoney(pend)} por pagar',
                                style: text.bodySmall?.copyWith(
                                    color: willOver ? Tk.danger : Tk.inkSoft,
                                    fontWeight: willOver ? FontWeight.w700 : FontWeight.w500)),
                          Text(
                              over
                                  ? 'Te pasaste ${formatMoney(spent - limit)}'
                                  : 'Quedan ${formatMoney(limit - spent)}',
                              style: text.bodySmall?.copyWith(
                                  color: over ? Tk.danger : Tk.inkSoft,
                                  fontWeight: over ? FontWeight.w700 : FontWeight.w500)),
                        ]),
                ),
                const SizedBox(width: Tk.s2),
                Icon(limit == null ? Icons.add : Icons.edit_outlined,
                    size: 20, color: Tk.inkSoft),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
